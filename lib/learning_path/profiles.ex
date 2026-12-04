defmodule LearningPath.Profiles do
  @moduledoc """
  The profiles context: a developer's known skills and goal skills.
  """

  alias LearningPath.Profiles.Profile
  alias LearningPath.Repo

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
end
