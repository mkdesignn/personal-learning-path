defmodule LearningPathWeb.PathHTML do
  @moduledoc """
  Pages rendered by `LearningPathWeb.PathController`.
  """
  use LearningPathWeb, :html

  import LearningPathWeb.LineComponents

  embed_templates "path_html/*"
end
