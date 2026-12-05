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

  @doc "Like `get_path_for_profile/1`, but raises (a 404 on the page) when there is no path."
  @spec get_path_for_profile!(Profile.t()) :: Path.t()
  def get_path_for_profile!(%Profile{} = profile) do
    get_path_for_profile(profile) || raise Ecto.NoResultsError, queryable: Path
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
            known_level(profile, gap.builds_on),
            profile.experience_years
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
    Multi.new()
    |> Multi.insert(:path, %Path{profile_id: profile.id, total_hours: sum_hours(steps)})
    |> Multi.insert_all(:steps, Step, fn %{path: path} ->
      Enum.map(steps, &Map.put(&1, :path_id, path.id))
    end)
    |> Repo.transaction()
    |> case do
      {:ok, %{path: path}} -> {:ok, Repo.preload(path, :steps)}
      {:error, _step, changeset, _changes} -> {:error, changeset}
    end
  end

  ## Changes

  @carried_fields [:completed_at, :study_plan, :study_plan_source, :debate, :opened_early_at]

  @doc """
  Rebuilds a profile's path after the profile changed, keeping the progress.

  The steps are worked out again from the profile. A step whose skill was on
  the old path keeps its done state and study plan; new skills come in as new
  steps, and skills no longer needed drop out. What changed is saved on the
  path's `changes`, when skills were added or removed.

  Returns `{:ok, nil, nil}` when the profile has no path, and
  `{:ok, nil, change}` when nothing is left to learn, so the path is removed.
  """
  @spec sync_path(Profile.t()) ::
          {:ok, Path.t() | nil, map() | nil} | {:error, term()}
  def sync_path(%Profile{} = profile) do
    case get_path_for_profile(profile) do
      nil -> {:ok, nil, nil}
      path -> rebuild(path, plan_steps(profile))
    end
  end

  defp rebuild(path, new_steps) do
    steps = carry_progress(path, new_steps)
    change = describe_change(path, steps)
    changed? = change["added"] != [] or change["removed"] != []

    Multi.new()
    |> Multi.delete_all(:old_steps, where(Step, path_id: ^path.id))
    |> save_steps(path, steps, if(changed?, do: change))
    |> Repo.transaction()
    |> case do
      {:ok, _} when steps == [] ->
        {:ok, nil, Map.put(change, "path_removed", true)}

      {:ok, %{path: path}} ->
        {:ok, Repo.preload(path, :steps, force: true), if(changed?, do: change)}

      {:error, _op, reason, _changes} ->
        {:error, reason}
    end
  end

  # A step whose skill was on the old path keeps its done state and plan.
  defp carry_progress(path, new_steps) do
    old = Map.new(path.steps, &{&1.skill_id, &1})

    Enum.map(new_steps, fn step ->
      old_step = old[step.skill_id]
      carried = Map.new(@carried_fields, &{&1, old_step && Map.get(old_step, &1)})
      step |> Map.merge(carried) |> Map.put(:path_id, path.id)
    end)
  end

  # Skill ids added and removed, done steps kept, and where "up next" was and is.
  defp describe_change(path, steps) do
    old_ids = Enum.map(path.steps, & &1.skill_id)
    new_ids = Enum.map(steps, & &1.skill_id)
    next_before = progress(path).next_step
    next_after = Enum.find(steps, &is_nil(&1.completed_at))

    %{
      "added" => new_ids -- old_ids,
      "removed" => old_ids -- new_ids,
      "kept_done" => Enum.count(steps, &(&1.completed_at != nil)),
      "next_before" => next_before && next_before.skill_id,
      "next_after" => next_after && next_after.skill_id,
      "at" => DateTime.utc_now(:second) |> DateTime.to_iso8601()
    }
  end

  # No steps left: the path goes. Otherwise the new steps go in, and a change
  # that added or removed skills joins the path's history.
  defp save_steps(multi, path, [], _change), do: Multi.delete(multi, :path, path)

  defp save_steps(multi, path, steps, change) do
    changes =
      if change,
        do: Enum.take([change | path.changes || []], Path.changes_kept()),
        else: path.changes

    multi
    |> Multi.insert_all(:steps, Step, steps)
    |> Multi.update(
      :path,
      Ecto.Changeset.change(path, total_hours: sum_hours(steps), changes: changes)
    )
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
    total_hours = sum_hours(steps)
    done_hours = sum_hours(done)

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
  When the path will be done at its pace: the hours left, the weeks they take,
  and the day you finish if you start `today`.
  """
  @spec schedule(Path.t(), Date.t()) :: %{
          hours_left: non_neg_integer(),
          weeks: non_neg_integer(),
          finish_on: Date.t()
        }
  def schedule(%Path{hours_per_week: pace} = path, %Date{} = today) do
    %{done_hours: done, total_hours: total} = progress(path)
    left = total - done

    %{
      hours_left: left,
      weeks: Estimate.weeks(left, pace),
      finish_on: Estimate.finish_date(left, pace, today)
    }
  end

  @doc "Sets how many hours a week you plan to spend, one of `Estimate.paces/0`."
  @spec set_pace(Path.t(), term()) :: {:ok, Path.t()} | {:error, Ecto.Changeset.t()}
  def set_pace(%Path{} = path, hours_per_week) do
    path
    |> Ecto.Changeset.cast(%{hours_per_week: hours_per_week}, [:hours_per_week])
    |> Ecto.Changeset.validate_required([:hours_per_week])
    |> Ecto.Changeset.validate_inclusion(:hours_per_week, Estimate.paces())
    |> Repo.update()
  end

  @doc """
  Days from building the path to ticking its last step, counting the first
  day, so a path done the day it was built took 1 day. Nil while steps are left.
  """
  @spec days_taken(Path.t()) :: pos_integer() | nil
  def days_taken(%Path{steps: steps} = path) do
    if steps != [] and Enum.all?(steps, &done?/1) do
      last = steps |> Enum.map(& &1.completed_at) |> Enum.max(DateTime)
      Date.diff(DateTime.to_date(last), DateTime.to_date(path.inserted_at)) + 1
    end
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
          locked?(path, step) -> :locked
          true -> :open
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

  @doc """
  Opens a locked step before the step it builds on is done. Only after the
  developer argued for it (see `LearningPath.Debates`), so the agent had its say.
  """
  @spec open_early(Path.t(), integer()) ::
          {:ok, Path.t()} | {:error, :not_found | :not_locked | :not_argued}
  def open_early(%Path{} = path, step_id) do
    with %Step{} = step <- Enum.find(path.steps, &(&1.id == step_id)) || {:error, :not_found},
         :ok <- if(locked?(path, step), do: :ok, else: {:error, :not_locked}),
         :ok <- if(step.debate, do: :ok, else: {:error, :not_argued}) do
      step
      |> Ecto.Changeset.change(opened_early_at: DateTime.utc_now(:second))
      |> Repo.update!()

      {:ok, Repo.preload(path, :steps, force: true)}
    end
  end

  @doc "Whether a step waits for the step it builds on."
  @spec locked?(Path.t(), Step.t()) :: boolean()
  def locked?(%Path{steps: steps}, %Step{} = step) do
    not done?(step) and not ready?(steps, step)
  end

  defp check_change(steps, step, true) do
    if ready?(steps, step), do: :ok, else: {:error, :locked}
  end

  defp check_change(steps, step, false) do
    if Enum.any?(steps_under(steps, step), &done?/1), do: {:error, :has_done_followers}, else: :ok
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

  @doc "The steps under a step on the line: the ones right after it with a greater depth."
  @spec steps_under([Step.t()], Step.t()) :: [Step.t()]
  def steps_under(steps, %Step{} = step) do
    steps
    |> Enum.drop_while(&(&1.id != step.id))
    |> Enum.drop(1)
    |> Enum.take_while(&(&1.depth > step.depth))
  end

  # A step is ready when the step it builds on is done, or when the developer
  # opened it early after arguing for it.
  defp ready?(_steps, %Step{opened_early_at: %DateTime{}}), do: true

  defp ready?(steps, step) do
    case builds_on_step(steps, step) do
      nil -> true
      parent -> done?(parent)
    end
  end

  defp done?(%Step{completed_at: completed_at}), do: completed_at != nil

  defp sum_hours(steps), do: steps |> Enum.map(& &1.hours) |> Enum.sum()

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
