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
        hours:
          Estimate.hours(
            Skills.level(gap.skill.id),
            gap.builds_on,
            known_level(profile, gap.builds_on)
          ),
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

  ## Progress

  @doc """
  Where a path stands: steps and hours done, the percent done by hours, and the
  next step to work on (nil when every step is done).
  """
  @spec progress(Path.t()) :: %{
          done_steps: non_neg_integer(),
          total_steps: non_neg_integer(),
          done_hours: non_neg_integer(),
          total_hours: non_neg_integer(),
          percent: 0..100,
          next_step: Step.t() | nil
        }
  def progress(%Path{steps: steps}) do
    done = Enum.filter(steps, &done?/1)
    total_hours = steps |> Enum.map(& &1.hours) |> Enum.sum()
    done_hours = done |> Enum.map(& &1.hours) |> Enum.sum()

    %{
      done_steps: length(done),
      total_steps: length(steps),
      done_hours: done_hours,
      total_hours: total_hours,
      percent: if(total_hours == 0, do: 0, else: div(done_hours * 100, total_hours)),
      # Steps are in learning order, so the first one not done always has the
      # step it builds on done already.
      next_step: Enum.find(steps, &(not done?(&1)))
    }
  end

  @doc """
  Each step's state, by id: `:done`, `:next` (the first step not done), `:open`
  (the step it builds on is done, so it can be started), or `:locked`.
  """
  @spec step_states(Path.t()) :: %{integer() => :done | :next | :open | :locked}
  def step_states(%Path{steps: steps} = path) do
    next = progress(path).next_step

    Map.new(steps, fn step ->
      state =
        cond do
          done?(step) -> :done
          next && step.id == next.id -> :next
          ready?(steps, step) -> :open
          true -> :locked
        end

      {step.id, state}
    end)
  end

  @doc """
  Whether a step can be marked as not done now: it is done, and no step that
  builds on it is done. Undo works from the bottom of a branch up.
  """
  @spec undoable?(Path.t(), Step.t()) :: boolean()
  def undoable?(%Path{steps: steps}, %Step{} = step) do
    done?(step) and check_change(steps, step, false) == :ok
  end

  @doc """
  Marks a step as done, or as not done.

  A step can only be done once the step it builds on is done: Express.js waits
  for Node.js. A step can only be undone while no step that builds on it is done.
  """
  @spec set_step_done(Path.t(), integer(), boolean()) ::
          {:ok, Path.t()} | {:error, :not_found | :locked | :has_done_followers}
  def set_step_done(%Path{steps: steps} = path, step_id, done?) do
    with %Step{} = step <- Enum.find(steps, &(&1.id == step_id)) || {:error, :not_found},
         :ok <- check_change(steps, step, done?) do
      completed_at = if done?, do: DateTime.utc_now(:second), else: nil

      step
      |> Ecto.Changeset.change(completed_at: completed_at)
      |> Repo.update!()

      {:ok, Repo.preload(path, :steps, force: true)}
    end
  end

  defp check_change(steps, step, true) do
    if ready?(steps, step), do: :ok, else: {:error, :locked}
  end

  defp check_change(steps, step, false) do
    if Enum.any?(followers(steps, step), &done?/1), do: {:error, :has_done_followers}, else: :ok
  end

  @doc "The step a step builds on, or nil for a step at the top of the line."
  @spec builds_on_step([Step.t()], Step.t()) :: Step.t() | nil
  def builds_on_step(_steps, %Step{depth: 0}), do: nil

  def builds_on_step(steps, %Step{} = step) do
    steps
    |> Enum.take_while(&(&1.id != step.id))
    |> Enum.reverse()
    |> Enum.find(&(&1.depth == step.depth - 1))
  end

  # Steps that sit under this one: the ones right after it with a greater depth.
  defp followers(steps, step) do
    steps
    |> Enum.drop_while(&(&1.id != step.id))
    |> tl()
    |> Enum.take_while(&(&1.depth > step.depth))
  end

  defp ready?(steps, step) do
    case builds_on_step(steps, step) do
      nil -> true
      parent -> done?(parent)
    end
  end

  defp done?(%Step{completed_at: completed_at}), do: completed_at != nil

  # How well the profile knows the skill a gap builds on. A skill known only
  # because a child of it is known has no level of its own: intermediate.
  defp known_level(_profile, nil), do: :intermediate

  defp known_level(profile, {_kind, skill}) do
    case Profile.skill_level(profile, skill.id) do
      %{level: level} -> level
      nil -> :intermediate
    end
  end
end
