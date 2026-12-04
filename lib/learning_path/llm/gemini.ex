defmodule LearningPath.LLM.Gemini do
  @moduledoc """
  Google Gemini as a `LearningPath.LLM` provider, through Req.

  Settings come from `config :learning_path, LearningPath.LLM.Gemini`:
  `api_key` (from the `GEMINI_API_KEY` env var), `model`, `retry_delay` in ms,
  and `req_options` (tests use these to plug in a stub). The time limit is set
  for every provider in `LearningPath.LLM`.
  """

  @behaviour LearningPath.LLM

  @base_url "https://generativelanguage.googleapis.com/v1beta"
  # Per HTTP attempt. LearningPath.LLM still caps the whole call.
  @receive_timeout 12_000

  @impl true
  def name, do: "Gemini"

  @impl true
  def request(system, prompt, schema, config) do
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
        headers: [{"x-goog-api-key", config[:api_key]}],
        json: body,
        # Gemini answers 503 or 429 when it is busy. Two quick retries usually
        # get through; the time limit in LearningPath.LLM still caps the call.
        retry: :transient,
        max_retries: 2,
        retry_delay: fn attempt -> Keyword.get(config, :retry_delay, 600) * (attempt + 1) end,
        receive_timeout: @receive_timeout,
        connect_options: [timeout: @receive_timeout]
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
