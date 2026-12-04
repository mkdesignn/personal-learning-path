defmodule LearningPath.Profiles.Profile do
  @moduledoc """
  A developer's skill profile:

  * the skills they know, each with a level and years of use (`skill_levels`);
  * their years of experience as a developer;
  * their goal: a role, a project or a new stack (`goal_kind`), described in
    their own words, and the skills it needs (`goal_skill_ids`).

  Skill ids point into the in-memory skill graph (`LearningPath.Skills`), so
  they are checked against the graph here instead of with foreign keys.
  """

  use Ecto.Schema
  import Ecto.Changeset

  alias LearningPath.Profiles.SkillLevel
  alias LearningPath.Skills

  @goal_kinds [:role, :project, :stack]

  schema "profiles" do
    field :name, :string
    field :known_skill_ids, {:array, :integer}, default: []
    embeds_many :skill_levels, SkillLevel, on_replace: :delete
    field :experience_years, :integer
    field :goal_kind, Ecto.Enum, values: @goal_kinds
    field :goal_description, :string
    field :goal_skill_ids, {:array, :integer}, default: []

    has_one :path, LearningPath.Paths.Path

    timestamps(type: :utc_datetime)
  end

  @type t :: %__MODULE__{}

  @doc "The kinds of goal: a role, a project or a new stack."
  @spec goal_kinds() :: [atom()]
  def goal_kinds, do: @goal_kinds

  @doc "The level of a known skill, or nil if the profile doesn't know it."
  @spec skill_level(t(), integer()) :: SkillLevel.t() | nil
  def skill_level(%__MODULE__{skill_levels: levels}, skill_id) do
    Enum.find(levels || [], &(&1.skill_id == skill_id))
  end

  @doc "The whole profile, as the profile form sends it."
  def changeset(profile, attrs) do
    attrs = levels_for_known_skills(profile, attrs)

    profile
    |> cast(attrs, [:name, :experience_years, :goal_kind, :goal_description])
    |> update_change(:name, &trim/1)
    |> update_change(:goal_description, &trim/1)
    |> validate_required([:name, :experience_years, :goal_kind, :goal_description],
      message: "can't be blank"
    )
    |> validate_length(:name, max: 80)
    |> validate_length(:goal_description, max: 160)
    |> validate_number(:experience_years, greater_than_or_equal_to: 0, less_than_or_equal_to: 50)
    |> cast_skills(attrs)
  end

  @doc """
  Only the known skills, their levels and the goal skills, for adding or
  removing a gap. Other fields are not checked, so a profile saved before a
  field became required can still change its gaps.
  """
  def skills_changeset(profile, attrs) do
    attrs = levels_for_known_skills(profile, attrs)
    profile |> change() |> cast_skills(attrs)
  end

  defp cast_skills(changeset, attrs) do
    changeset
    |> cast(attrs, [:known_skill_ids, :goal_skill_ids])
    |> cast_embed(:skill_levels, with: &SkillLevel.changeset/2)
    |> update_change(:known_skill_ids, &Enum.uniq/1)
    |> update_change(:goal_skill_ids, &Enum.uniq/1)
    |> validate_has_goal()
    |> validate_skill_ids(:known_skill_ids)
    |> validate_skill_ids(:goal_skill_ids)
    |> validate_goals_not_known()
  end

  # Not `validate_length/3`: it only runs on a change, and the default `[]` is no change.
  defp validate_has_goal(changeset) do
    case get_field(changeset, :goal_skill_ids) do
      [_ | _] -> changeset
      _ -> add_error(changeset, :goal_skill_ids, "pick at least one goal skill")
    end
  end

  # A skill you already know can't be a goal. Implied parents are not checked
  # here: knowing MySQL makes SQL a covered goal in gap analysis, not an error.
  defp validate_goals_not_known(changeset) do
    known = changeset |> get_field(:known_skill_ids) |> MapSet.new()

    case Enum.filter(get_field(changeset, :goal_skill_ids), &MapSet.member?(known, &1)) do
      [] ->
        changeset

      overlap ->
        names = Enum.map_join(overlap, ", ", &skill_name/1)
        add_error(changeset, :goal_skill_ids, "you already know #{names}")
    end
  end

  defp skill_name(id) do
    case Skills.fetch_skill(id) do
      {:ok, skill} -> skill.name
      :error -> to_string(id)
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

  # The form sends levels as a map keyed by skill id, for every skill on the
  # page, ticked or not. Keep one entry per known skill, in the same order, and
  # give a known skill with no level sent the level it had, or intermediate.
  defp levels_for_known_skills(profile, %{} = attrs) do
    attrs = Map.new(attrs, fn {key, value} -> {to_string(key), value} end)

    if Map.has_key?(attrs, "known_skill_ids") or Map.has_key?(attrs, "skill_levels") do
      known = attrs |> Map.get("known_skill_ids", profile.known_skill_ids) |> to_ids()
      sent = Map.get(attrs, "skill_levels") || %{}
      before = Map.new(profile.skill_levels || [], &{&1.skill_id, &1})

      levels =
        for id <- known do
          given = sent_level(sent, id)
          old = before[id]

          %{
            "skill_id" => id,
            "level" => blank_to_nil(given["level"]) || (old && old.level) || :intermediate,
            "years" =>
              if(Map.has_key?(given, "years"),
                do: blank_to_nil(given["years"]),
                else: old && old.years
              )
          }
        end

      Map.put(attrs, "skill_levels", levels)
    else
      attrs
    end
  end

  defp sent_level(sent, id) when is_map(sent),
    do: Map.get(sent, to_string(id)) || Map.get(sent, id) || %{}

  defp sent_level(_sent, _id), do: %{}

  # Bad ids are kept out here; the cast of known_skill_ids reports them.
  defp to_ids(ids) when is_list(ids) do
    ids
    |> Enum.flat_map(fn
      id when is_integer(id) -> [id]
      id when is_binary(id) -> with {int, ""} <- Integer.parse(id), do: [int], else: (_ -> [])
      _ -> []
    end)
    |> Enum.uniq()
  end

  defp to_ids(_ids), do: []

  # Clearing a field on edit gives a nil change, which String.trim/1 refuses.
  defp trim(nil), do: nil
  defp trim(text), do: String.trim(text)

  defp blank_to_nil(""), do: nil
  defp blank_to_nil(value), do: value
end
