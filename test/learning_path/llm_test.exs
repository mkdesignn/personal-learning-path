defmodule LearningPath.LLMTest do
  use ExUnit.Case, async: true

  alias LearningPath.LLM

  # The provider's failures are logged on purpose.
  @moduletag :capture_log

  # A provider that answers from its config, to test what LLM does around it.
  defmodule FakeProvider do
    @behaviour LearningPath.LLM

    @impl true
    def name, do: "Fake"

    @impl true
    def request(_system, prompt, _schema, config) do
      case config[:mode] do
        :echo -> {:ok, %{"prompt" => prompt}}
        :slow -> receive(do: (:never -> :ok), after: (1_000 -> {:ok, %{}}))
        :crash -> raise "boom"
        :busy -> {:error, {:http_status, 503}}
      end
    end
  end

  defp ask(opts),
    do:
      LLM.generate_json(
        "system",
        "hello",
        %{},
        Keyword.merge([provider: FakeProvider, api_key: "k"], opts)
      )

  test "uses the provider it is given" do
    assert ask(mode: :echo) == {:ok, %{"prompt" => "hello"}}
  end

  test "no key means no call" do
    assert ask(mode: :crash, api_key: nil) == {:error, :no_api_key}
    assert ask(mode: :crash, api_key: "") == {:error, :no_api_key}
  end

  test "a slow provider is cut off at the timeout" do
    {time, result} = :timer.tc(fn -> ask(mode: :slow, timeout: 50) end)
    assert result == {:error, :timeout}
    assert time < 500_000
  end

  test "a crash in the provider is an error, not a crash for the caller" do
    assert ask(mode: :crash) == {:error, :crashed}
  end

  test "provider errors come back as they are" do
    assert ask(mode: :busy) == {:error, {:http_status, 503}}
  end

  test "the name of the provider that is set up" do
    assert LLM.name() == "Gemini"
  end
end
