defmodule LearningPath.Skills.Skill do
  @moduledoc """
  One node of the skill graph. A skill with a `parent_id` builds on its parent,
  for example TypeScript builds on JavaScript.
  """

  @enforce_keys [:id, :name]
  defstruct [:id, :name, :parent_id]

  @type id :: pos_integer()
  @type t :: %__MODULE__{id: id(), name: String.t(), parent_id: id() | nil}
end
