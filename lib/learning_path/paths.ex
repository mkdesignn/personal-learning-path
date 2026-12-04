defmodule LearningPath.Paths do
  @moduledoc """
  The paths context: turns a profile's gaps into a saved, ordered learning path.

  Steps follow the gap tree from top to bottom, so every skill comes right after
  the skill it builds on: JavaScript, Node.js, Express.js, then TypeScript.
  """

  import Ecto.Query

  alias Ecto.Multi
  alias LearningPath.Paths.{Estimate, Path, Step}
  alias LearningPath.Profiles
  alias LearningPath.Profiles.Profile
  alias LearningPath.Repo
  alias LearningPath.Skills
  alias LearningPath.Skills.GapAnalysis

  @doc "The profile's path with its steps in order, or nil if it has none yet."
  @spec get_path_for_profile(Profile.t()) :: Path.t() | nil
  def get_path_for_profile(%Profile{id: profile_id}) do
    Path
    |> where(profile_id: ^profile_id)
    |> preload(:steps)
    |> Repo.one()
  end

  @doc """
  Builds and saves the path for a profile. A profile has one path, so if it
  already has one, that path is returned as it is.
  """
  @spec create_path(Profile.t()) ::
          {:ok, Path.t()} | {:error, :nothing_to_learn} | {:error, Ecto.Changeset.t()}
  def create_path(%Profile{} = profile) do
    case get_path_for_profile(profile) do
      %Path{} = path -> {:ok, path}
      nil -> profile |> plan_steps() |> insert_path(profile)
    end
  end

  @doc """
  The steps a profile's path would have, in learning order, without saving them.
  Each is a map with the fields of `LearningPath.Paths.Step`.
  """
  @spec plan_steps(Profile.t()) :: [map()]
  def plan_steps(%Profile{} = profile) do
    profile
    |> Profiles.analyze_gaps()
    |> GapAnalysis.tree()
    |> flatten(0)
    |> Enum.with_index(1)
    |> Enum.map(fn {{gap, depth}, position} ->
      {builds_on_id, builds_on_kind} = builds_on_fields(gap.builds_on)

      %{
        position: position,
        skill_id: gap.skill.id,
        depth: depth,
        goal: gap.reason == :goal,
        hours: Estimate.hours(Skills.level(gap.skill.id), gap.builds_on),
        builds_on_skill_id: builds_on_id,
        builds_on_kind: builds_on_kind
      }
    end)
  end

  defp flatten(branches, depth) do
    Enum.flat_map(branches, fn %{gap: gap, children: children} ->
      [{gap, depth} | flatten(children, depth + 1)]
    end)
  end

  defp builds_on_fields(nil), do: {nil, nil}
  defp builds_on_fields({kind, skill}), do: {skill.id, Atom.to_string(kind)}

  defp insert_path([], _profile), do: {:error, :nothing_to_learn}

  defp insert_path(steps, profile) do
    total = steps |> Enum.map(& &1.hours) |> Enum.sum()

    Multi.new()
    |> Multi.insert(:path, %Path{profile_id: profile.id, total_hours: total})
    |> Multi.insert_all(:steps, Step, fn %{path: path} ->
      Enum.map(steps, &Map.put(&1, :path_id, path.id))
    end)
    |> Repo.transaction()
    |> case do
      {:ok, %{path: path}} -> {:ok, Repo.preload(path, :steps)}
      {:error, _step, changeset, _changes} -> {:error, changeset}
    end
  end
end
