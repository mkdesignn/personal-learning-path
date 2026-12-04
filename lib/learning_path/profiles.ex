defmodule LearningPath.Profiles do
  @moduledoc """
  The profiles context: a developer's known skills and goal skills.
  """

  alias LearningPath.Profiles.Profile
  alias LearningPath.Repo
  alias LearningPath.Skills
  alias LearningPath.Skills.GapAnalysis

  @spec get_profile!(term()) :: Profile.t()
  def get_profile!(id), do: Repo.get!(Profile, id)

  @spec create_profile(map()) :: {:ok, Profile.t()} | {:error, Ecto.Changeset.t()}
  def create_profile(attrs) do
    %Profile{}
    |> Profile.changeset(attrs)
    |> Repo.insert()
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
