defmodule LearningPathWeb.PathController do
  use LearningPathWeb, :controller

  alias LearningPath.Paths
  alias LearningPath.Paths.Estimate
  alias LearningPath.Profiles
  alias LearningPath.Skills
  alias LearningPath.StudyPlans

  def create(conn, %{"profile_id" => profile_id}) do
    profile = Profiles.get_profile!(profile_id)

    case Paths.create_path(profile) do
      {:ok, _path} ->
        conn
        |> put_flash(:info, "Learning path ready.")
        |> redirect(to: ~p"/profiles/#{profile}/path")

      {:error, :nothing_to_learn} ->
        conn
        |> put_flash(
          :error,
          "You already cover every goal, so there is nothing to put on a path."
        )
        |> redirect(to: ~p"/profiles/#{profile}")

      {:error, _changeset} ->
        conn
        |> put_flash(:error, "The path could not be saved. Try again.")
        |> redirect(to: ~p"/profiles/#{profile}")
    end
  end

  def show(conn, %{"profile_id" => profile_id}) do
    profile = Profiles.get_profile!(profile_id)

    case Paths.get_path_for_profile(profile) do
      nil ->
        conn
        |> put_flash(:error, "Build the learning path first.")
        |> redirect(to: ~p"/profiles/#{profile}")

      path ->
        progress = Paths.progress(path)

        render(conn, :show,
          page_title: "Learning path for #{profile.name}",
          profile: profile,
          path: path,
          progress: progress,
          next_name: progress.next_step && Skills.name(progress.next_step.skill_id),
          nodes: step_nodes(path, Paths.step_states(path)),
          weeks: Estimate.weeks(path.total_hours - progress.done_hours),
          hours_per_week: Estimate.hours_per_week(),
          # Coming back from ticking a step or asking for a plan: don't draw the
          # line in again, and
          # mark the step that changed so its marker can pop.
          animate?: is_nil(conn.params["step"]) and is_nil(conn.params["plan"]),
          changed_position: conn.params["step"],
          # Coming back from asking for a study plan: show it open.
          open_plan: conn.params["plan"],
          graph_plans: graph_plans(profile, path)
        )
    end
  end

  # Steps whose skill left the graph are skipped, so an old path still opens.
  defp step_nodes(path, states) do
    for step <- path.steps, {:ok, skill} <- [Skills.fetch_skill(step.skill_id)] do
      %{
        step: step,
        status: states[step.id],
        undoable?: Paths.undoable?(path, step),
        skill: skill,
        goal?: step.goal,
        depth: step.depth,
        hours: step.hours,
        builds_on: builds_on(step)
      }
    end
  end

  defp builds_on(%{builds_on_skill_id: nil}), do: nil

  defp builds_on(%{builds_on_skill_id: id, builds_on_kind: kind}) do
    case Skills.fetch_skill(id) do
      {:ok, skill} -> {builds_on_kind(kind), skill}
      :error -> nil
    end
  end

  defp builds_on_kind("parent"), do: :parent
  defp builds_on_kind("sibling"), do: :sibling

  # For every plan the language model wrote, the plan the same step gets
  # without it, to show side by side.
  defp graph_plans(profile, path) do
    for step <- path.steps, step.study_plan_source == "gemini", into: %{} do
      {step.id, StudyPlans.graph_plan(profile, path.steps, step)}
    end
  end
end
