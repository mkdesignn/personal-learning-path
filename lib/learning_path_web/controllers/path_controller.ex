defmodule LearningPathWeb.PathController do
  use LearningPathWeb, :controller

  alias LearningPath.Paths
  alias LearningPath.Paths.Estimate
  alias LearningPath.Profiles
  alias LearningPath.Skills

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
        render(conn, :show,
          page_title: "Learning path for #{profile.name}",
          profile: profile,
          path: path,
          nodes: step_nodes(path.steps),
          weeks: Estimate.weeks(path.total_hours),
          hours_per_week: Estimate.hours_per_week()
        )
    end
  end

  # Steps whose skill left the graph are skipped, so an old path still opens.
  defp step_nodes(steps) do
    for step <- steps, {:ok, skill} <- [Skills.fetch_skill(step.skill_id)] do
      %{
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
end
