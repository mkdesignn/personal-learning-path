defmodule LearningPath.Profiles do
  @moduledoc """
  The profiles context: a developer's known skills and goal skills.
  """

  import Ecto.Query

  alias LearningPath.Profiles.Profile
  alias LearningPath.Repo
  alias LearningPath.Skills
  alias LearningPath.Skills.GapAnalysis

  @doc "Every stored profile, newest first, with its path and steps preloaded."
  @spec list_profiles() :: [Profile.t()]
  def list_profiles do
    Profile
    |> order_by(desc: :inserted_at, desc: :id)
    |> preload(path: :steps)
    |> Repo.all()
  end

  @spec get_profile!(term()) :: Profile.t()
  def get_profile!(id), do: Repo.get!(Profile, id)

  @spec create_profile(map()) :: {:ok, Profile.t()} | {:error, Ecto.Changeset.t()}
  def create_profile(attrs) do
    %Profile{}
    |> Profile.changeset(attrs)
    |> Repo.insert()
  end

  @spec update_profile(Profile.t(), map()) :: {:ok, Profile.t()} | {:error, Ecto.Changeset.t()}
  def update_profile(%Profile{} = profile, attrs) do
    profile
    |> Profile.changeset(attrs)
    |> Repo.update()
  end

  @doc "Deletes a profile. Its path and steps go with it (on_delete in the migrations)."
  @spec delete_profile(Profile.t()) :: {:ok, Profile.t()} | {:error, Ecto.Changeset.t()}
  def delete_profile(%Profile{} = profile), do: Repo.delete(profile)

  # Gap changes touch only the skill lists.
  defp update_skills(profile, attrs) do
    profile
    |> Profile.skills_changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Adds a skill to the gaps by making it a goal. Its missing parents come with
  it. Refused (with the changeset) if the skill is known or already a goal.
  """
  @spec add_goal_skill(Profile.t(), integer()) ::
          {:ok, Profile.t()} | {:error, Ecto.Changeset.t()}
  def add_goal_skill(%Profile{} = profile, skill_id) do
    if skill_id in profile.goal_skill_ids do
      {:error,
       profile
       |> Profile.changeset(%{})
       |> Ecto.Changeset.add_error(:goal_skill_ids, "is already a goal")}
    else
      update_skills(profile, %{"goal_skill_ids" => profile.goal_skill_ids ++ [skill_id]})
    end
  end

  @doc """
  Takes a skill off the gaps. A goal is dropped from the goals; it stays on the
  line only if another goal still needs it. A skill that is only needed on the
  way can't be skipped, as the goals need it, so removing it means you already
  know it: it moves to your known skills.
  """
  @spec remove_gap(Profile.t(), integer()) ::
          {:ok, Profile.t(), :goal_removed | :marked_known}
          | {:error, :last_goal | :not_a_gap | Ecto.Changeset.t()}
  def remove_gap(%Profile{} = profile, skill_id) do
    missing_ids = profile |> analyze_gaps() |> Map.fetch!(:missing) |> Enum.map(& &1.skill.id)

    cond do
      skill_id in profile.goal_skill_ids and length(profile.goal_skill_ids) == 1 ->
        {:error, :last_goal}

      skill_id in profile.goal_skill_ids ->
        with {:ok, profile} <-
               update_skills(profile, %{
                 "goal_skill_ids" => List.delete(profile.goal_skill_ids, skill_id)
               }),
             do: {:ok, profile, :goal_removed}

      skill_id in missing_ids ->
        with {:ok, profile} <-
               update_skills(profile, %{
                 "known_skill_ids" => profile.known_skill_ids ++ [skill_id]
               }),
             do: {:ok, profile, :marked_known}

      true ->
        {:error, :not_a_gap}
    end
  end

  @spec change_profile(Profile.t(), map()) :: Ecto.Changeset.t()
  def change_profile(%Profile{} = profile, attrs \\ %{}) do
    Profile.changeset(profile, attrs)
  end

  @doc """
  The skills a profile is missing for its goals, parents first.

  Skill ids that are no longer in the graph are left out, so a profile saved
  before the graph changed still gets an answer instead of an error.
  """
  @spec analyze_gaps(Profile.t()) :: GapAnalysis.t()
  def analyze_gaps(%Profile{} = profile) do
    goal_ids = Enum.filter(profile.goal_skill_ids, &match?({:ok, _}, Skills.fetch_skill(&1)))
    {:ok, analysis} = Skills.analyze_gaps(profile.known_skill_ids, goal_ids)
    analysis
  end
end
