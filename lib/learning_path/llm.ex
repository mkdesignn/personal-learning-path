defmodule LearningPath.LLM do
  @moduledoc """
  Asks a language model for JSON, whichever provider is set up.

  A provider is a module that implements this behaviour: it sends one request
  and turns the answer into a map. Everything around the request is done here,
  the same for every provider:

  * no API key means `{:error, :no_api_key}` without a call;
  * the request runs in a task under `LearningPath.TaskSupervisor` and is
    killed after the timeout (12 seconds by default), so a caller always gets
    an answer in time;
  * a crash in the provider becomes `{:error, :crashed}`;
  * failures are logged with the reason only, never the key or the text.

  Settings: `config :learning_path, LearningPath.LLM, provider: module,
  timeout: ms`, and each provider reads its own config (see
  `LearningPath.LLM.Gemini`). Gemini is the only provider so far; another one,
  like Claude or a local model, only needs to implement `c:request/4` and
  `c:name/0`.
  """

  require Logger

  @default_provider LearningPath.LLM.Gemini
  @default_timeout 12_000

  @type reason ::
          :no_api_key
          | :timeout
          | :bad_response
          | {:http_status, pos_integer()}
          | :unreachable
          | :crashed

  @doc "Sends one request and returns the decoded JSON answer."
  @callback request(
              system :: String.t(),
              prompt :: String.t(),
              schema :: map(),
              config :: keyword()
            ) ::
              {:ok, map()} | {:error, reason()}

  @doc "The provider's name as shown to people, like \"Gemini\"."
  @callback name() :: String.t()

  @doc """
  Sends `prompt` with a `system` instruction and asks for JSON that matches
  `schema`. `opts` override the settings, which tests use (`api_key: nil`,
  `provider: SomeModule`).
  """
  @spec generate_json(String.t(), String.t(), map(), keyword()) ::
          {:ok, map()} | {:error, reason()}
  def generate_json(system, prompt, schema, opts \\ []) do
    {provider, timeout, config} = settings(opts)

    case config[:api_key] do
      key when is_binary(key) and key != "" ->
        run_in_time(fn -> provider.request(system, prompt, schema, config) end, timeout)

      _ ->
        {:error, :no_api_key}
    end
    |> log_failure(provider)
  end

  @doc "The name of the provider that is set up, for the pages."
  @spec name() :: String.t()
  def name do
    {provider, _timeout, _config} = settings([])
    provider.name()
  end

  defp settings(opts) do
    llm = Application.get_env(:learning_path, __MODULE__, [])
    provider = Keyword.get(opts, :provider) || Keyword.get(llm, :provider, @default_provider)
    timeout = Keyword.get(opts, :timeout) || Keyword.get(llm, :timeout, @default_timeout)
    config = Keyword.merge(Application.get_env(:learning_path, provider, []), opts)
    {provider, timeout, config}
  end

  defp run_in_time(fun, timeout) do
    task = Task.Supervisor.async_nolink(LearningPath.TaskSupervisor, fun)

    case Task.yield(task, timeout) || Task.shutdown(task, :brutal_kill) do
      {:ok, result} -> result
      {:exit, _reason} -> {:error, :crashed}
      nil -> {:error, :timeout}
    end
  end

  defp log_failure({:error, reason} = result, provider) do
    Logger.warning("#{provider.name()} call failed: #{inspect(reason)}")
    result
  end

  defp log_failure(result, _provider), do: result
end
