defmodule LearningPath.LLM.Answer do
  @moduledoc """
  Checks for the fields of a language model's answer. A model can send back
  anything, so each field is checked before it is saved or shown.
  """

  @doc "Trimmed text that is not empty and at most `max` characters long."
  @spec text(term(), pos_integer()) :: {:ok, String.t()} | :error
  def text(value, max) when is_binary(value) do
    value = String.trim(value)
    if value != "" and String.length(value) <= max, do: {:ok, value}, else: :error
  end

  def text(_value, _max), do: :error

  @doc "A list with a count in `range`, each item passing `text/2` with `max`."
  @spec items(term(), Range.t(), pos_integer()) :: {:ok, [String.t()]} | :error
  def items(items, range, max) when is_list(items) do
    items = Enum.map(items, &text(&1, max))

    if length(items) in range and Enum.all?(items, &match?({:ok, _}, &1)),
      do: {:ok, Enum.map(items, &elem(&1, 1))},
      else: :error
  end

  def items(_items, _range, _max), do: :error
end
