defmodule LearningPath.Profiles.Profile do
  @moduledoc """
  A developer's skill profile: the skills they know and the goal skills they want.

  Skill ids point into the in-memory skill graph (`LearningPath.Skills`), so
  they are checked against the graph here instead of with foreign keys.
  """

  use Ecto.Schema
  import Ecto.Changeset

  alias LearningPath.Skills

  schema "profiles" do
    field :name, :string
    field :known_skill_ids, {:array, :integer}, default: []
    field :goal_skill_ids, {:array, :integer}, default: []

    timestamps(type: :utc_datetime)
  end

  @type t :: %__MODULE__{}

  @doc false
  def changeset(profile, attrs) do
    profile
    |> cast(attrs, [:name, :known_skill_ids, :goal_skill_ids])
    |> update_change(:name, &String.trim/1)
    |> validate_required([:name])
    |> validate_length(:name, max: 80)
    |> update_change(:known_skill_ids, &Enum.uniq/1)
    |> update_change(:goal_skill_ids, &Enum.uniq/1)
    |> validate_has_goal()
    |> validate_skill_ids(:known_skill_ids)
    |> validate_skill_ids(:goal_skill_ids)
  end

  # Not `validate_length/3`: it only runs on a change, and the default `[]` is no change.
  defp validate_has_goal(changeset) do
    case get_field(changeset, :goal_skill_ids) do
      [_ | _] -> changeset
      _ -> add_error(changeset, :goal_skill_ids, "pick at least one goal skill")
    end
  end

  defp validate_skill_ids(changeset, field) do
    validate_change(changeset, field, fn ^field, ids ->
      case Enum.reject(ids, &match?({:ok, _}, Skills.fetch_skill(&1))) do
        [] -> []
        unknown -> [{field, "has unknown skills: #{Enum.join(unknown, ", ")}"}]
      end
    end)
  end
end
