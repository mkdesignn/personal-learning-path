defmodule LearningPathWeb.PathHTML do
  @moduledoc """
  Pages rendered by `LearningPathWeb.PathController`.
  """
  use LearningPathWeb, :html

  import LearningPathWeb.LineComponents

  embed_templates "path_html/*"

  @doc "How a step's progress state is drawn on the line."
  def line_status(:done), do: :done
  def line_status(:next), do: :next
  def line_status(:locked), do: :locked
  def line_status(:open), do: :todo

  @doc "The label next to the step to work on now."
  def badge(:next, 0), do: "Start here"
  def badge(:next, _done_steps), do: "Up next"
  def badge(_status, _done_steps), do: nil
end
