defmodule LearningPath.Gemini do
  @moduledoc """
  A small Gemini client that asks for JSON and always comes back in time.

  `generate_json/3` returns `{:ok, map}` or `{:error, reason}`, never raises,
  and never takes longer than the timeout (12 seconds by default): the call runs
  in a task under `LearningPath.TaskSupervisor` and is killed when time is up.
  Callers decide what to show instead when it fails.

  Settings come from `config :learning_path, LearningPath.Gemini`: `api_key`
  (from the `GEMINI_API_KEY` env var), `model`, `timeout` in ms, `retry_delay`
  in ms (busy answers like 503 are retried twice), and `req_options` (tests
  use these to plug in a stub).
  """

  require Logger

  @base_url "https://generativelanguage.googleapis.com/v1beta"
  @default_timeout 12_000

  @type reason ::
          :no_api_key
          | :timeout
          | :bad_response
          | {:http_status, pos_integer()}
          | :unreachable
          | :crashed

  @doc """
  Sends `prompt` with a `system` instruction and asks for JSON that matches
  `schema` (Gemini's response schema format). Returns the decoded JSON.
  """
  @spec generate_json(String.t(), String.t(), map(), keyword()) ::
          {:ok, map()} | {:error, reason()}
  def generate_json(system, prompt, schema, opts \\ []) do
    config = Keyword.merge(Application.get_env(:learning_path, __MODULE__, []), opts)

    case config[:api_key] do
      key when is_binary(key) and key != "" -> call_in_time(key, system, prompt, schema, config)
      _ -> {:error, :no_api_key}
    end
  end

  defp call_in_time(key, system, prompt, schema, config) do
    timeout = Keyword.get(config, :timeout, @default_timeout)

    task =
      Task.Supervisor.async_nolink(LearningPath.TaskSupervisor, fn ->
        request(key, system, prompt, schema, config, timeout)
      end)

    result =
      case Task.yield(task, timeout) || Task.shutdown(task, :brutal_kill) do
        {:ok, result} -> result
        {:exit, _} -> {:error, :crashed}
        nil -> {:error, :timeout}
      end

    with {:error, reason} <- result do
      # The reason only: never the key, the prompt or the answer.
      Logger.warning("Gemini call failed: #{inspect(reason)}")
      result
    end
  end

  defp request(key, system, prompt, schema, config, timeout) do
    body = %{
      systemInstruction: %{parts: [%{text: system}]},
      contents: [%{role: "user", parts: [%{text: prompt}]}],
      generationConfig: %{
        responseMimeType: "application/json",
        responseSchema: schema,
        temperature: 0.4
      }
    }

    req =
      Req.new(
        url: "#{@base_url}/models/#{config[:model]}:generateContent",
        headers: [{"x-goog-api-key", key}],
        json: body,
        # Gemini answers 503 or 429 when it is busy. Two quick retries usually
        # get through; the hard timeout above still caps the whole call.
        retry: :transient,
        max_retries: 2,
        retry_delay: fn attempt -> Keyword.get(config, :retry_delay, 600) * (attempt + 1) end,
        receive_timeout: timeout,
        connect_options: [timeout: timeout]
      )
      |> Req.merge(Keyword.get(config, :req_options, []))

    case Req.post(req) do
      {:ok, %Req.Response{status: 200, body: body}} -> decode(body)
      {:ok, %Req.Response{status: status}} -> {:error, {:http_status, status}}
      {:error, %Req.TransportError{reason: :timeout}} -> {:error, :timeout}
      {:error, _exception} -> {:error, :unreachable}
    end
  end

  # The JSON answer comes back as text inside the first candidate.
  defp decode(%{"candidates" => [%{"content" => %{"parts" => [_ | _] = parts}} | _]}) do
    text = Enum.map_join(parts, &Map.get(&1, "text", ""))

    case Jason.decode(text) do
      {:ok, %{} = json} -> {:ok, json}
      _ -> {:error, :bad_response}
    end
  end

  defp decode(_body), do: {:error, :bad_response}
end
