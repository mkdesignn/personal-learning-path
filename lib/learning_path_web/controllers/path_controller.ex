defmodule LearningPathWeb.PathController do
  use LearningPathWeb, :controller

  alias LearningPath.Paths
  alias LearningPath.Paths.Estimate
  alias LearningPath.Profiles
  alias LearningPath.Skills
  alias LearningPath.StudyPlans
  alias LearningPathWeb.PathHTML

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

  @doc "Sets the pace: how many hours a week you plan to spend."
  def update(conn, %{"profile_id" => profile_id} = params) do
    profile = Profiles.get_profile!(profile_id)
    path = Paths.get_path_for_profile!(profile)

    case Paths.set_pace(path, params["hours_per_week"]) do
      {:ok, path} ->
        %{finish_on: finish_on} = Paths.schedule(path, Date.utc_today())

        conn
        |> put_flash(
          :info,
          "At #{path.hours_per_week} hours a week, you finish around #{PathHTML.day_text(finish_on)}."
        )
        |> redirect(to: ~p"/profiles/#{profile}/path?pace=1")

      {:error, _changeset} ->
        conn
        |> put_flash(:error, "Pick 5, 10 or 20 hours a week.")
        |> redirect(to: ~p"/profiles/#{profile}/path?pace=1")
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
        schedule = Paths.schedule(path, Date.utc_today())

        render(conn, :show,
          page_title: "Learning path for #{profile.name}",
          profile: profile,
          path: path,
          progress: progress,
          next_name: progress.next_step && Skills.name(progress.next_step.skill_id),
          nodes: PathHTML.step_nodes(path),
          paces: Estimate.paces(),
          days_taken: Paths.days_taken(path),
          hours_left: schedule.hours_left,
          weeks: schedule.weeks,
          finish_on: schedule.finish_on,
          # Coming back from ticking a step, asking for a plan or setting the
          # pace: don't draw the line in again, and mark the step that changed
          # so its marker can pop.
          animate?: Enum.all?(["step", "plan", "pace"], &is_nil(conn.params[&1])),
          changed_position: conn.params["step"],
          # Coming back from asking for a study plan: show it open.
          open_plan: conn.params["plan"],
          graph_plans: graph_plans(profile, path)
        )
    end
  end

  # For every plan the language model wrote, the plan the same step gets
  # without it, to show side by side.
  defp graph_plans(profile, path) do
    for step <- path.steps, step.study_plan_source == "gemini", into: %{} do
      {step.id, StudyPlans.graph_plan(profile, path.steps, step)}
    end
  end
end
