defmodule LearningPath.Paths.Step do
  @moduledoc """
  One skill to learn on a path.

  * `position` is the learning order, from 1.
  * `depth` is how far the step sits under the step it builds on: 0 for a skill
    you can start now, 1 for a skill that needs the step above it, and so on.
  * `goal` tells a goal skill from a skill needed on the way.
  * `builds_on_skill_id` and `builds_on_kind` (`"parent"` or `"sibling"`) point
    at a skill the developer knows that makes this one easier, if any.
  * `completed_at` is when the step was marked as done, or nil.
  * `study_plan` is the step's study plan, if one was asked for (see
    `LearningPath.StudyPlans`), and `study_plan_source` says who wrote it:
    `"gemini"` or `"fallback"`.
  """

  use Ecto.Schema

  alias LearningPath.Paths.Path

  schema "path_steps" do
    field :position, :integer
    field :skill_id, :integer
    field :depth, :integer
    field :goal, :boolean
    field :hours, :integer
    field :builds_on_skill_id, :integer
    field :builds_on_kind, :string
    field :completed_at, :utc_datetime
    field :study_plan, :map
    field :study_plan_source, :string

    belongs_to :path, Path
  end

  @type t :: %__MODULE__{}
end
