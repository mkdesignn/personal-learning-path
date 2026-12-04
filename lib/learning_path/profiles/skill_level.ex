defmodule LearningPath.Profiles.SkillLevel do
  @moduledoc """
  How well a developer knows one of their skills: a level and, if they say,
  how many years they have used it. Embedded in `LearningPath.Profiles.Profile`.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @levels [:beginner, :intermediate, :advanced]

  @primary_key false
  embedded_schema do
    field :skill_id, :integer
    field :level, Ecto.Enum, values: @levels, default: :intermediate
    field :years, :integer
  end

  @type level :: :beginner | :intermediate | :advanced
  @type t :: %__MODULE__{skill_id: integer(), level: level(), years: non_neg_integer() | nil}

  @doc "The levels, from least to most."
  @spec levels() :: [level()]
  def levels, do: @levels

  @doc false
  def changeset(skill_level, attrs) do
    skill_level
    |> cast(attrs, [:skill_id, :level, :years])
    |> validate_required([:skill_id, :level])
    |> validate_number(:years, greater_than_or_equal_to: 0, less_than_or_equal_to: 50)
  end
end
