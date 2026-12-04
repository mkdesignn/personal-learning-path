defmodule LearningPathWeb.PathStepController do
  @moduledoc "Marks a step on a learning path as done or not done."
  use LearningPathWeb, :controller

  alias LearningPath.Paths
  alias LearningPath.Profiles
  alias LearningPath.Skills

  def update(conn, %{"profile_id" => profile_id, "id" => step_id} = params) do
    profile = Profiles.get_profile!(profile_id)
    path = Paths.get_path_for_profile(profile) || raise Ecto.NoResultsError, queryable: Paths.Path
    done? = params["done"] == "true"

    {step_id, ""} = Integer.parse(step_id)
    step = Enum.find(path.steps, &(&1.id == step_id))

    conn =
      case Paths.set_step_done(path, step_id, done?) do
        {:ok, path} ->
          put_flash(conn, :info, done_message(step, done?, Paths.progress(path)))

        {:error, :locked} ->
          put_flash(conn, :error, "Finish the step it builds on first.")

        {:error, :has_done_followers} ->
          put_flash(conn, :error, "Undo the steps that build on this one first.")

        {:error, :not_found} ->
          put_flash(conn, :error, "That step is not on this path.")
      end

    position = if step, do: step.position, else: 1
    # No #anchor: the browser would jump to it. assets/js/path_progress.js keeps
    # the scroll position and glides to the next step instead.
    redirect(conn, to: ~p"/profiles/#{profile}/path?step=#{position}")
  end

  defp done_message(step, false, _progress), do: "#{name(step.skill_id)} is back on your list."

  defp done_message(_step, true, %{next_step: nil}),
    do: "Path complete. You learned every skill on it."

  defp done_message(step, true, %{next_step: next}),
    do: "#{name(step.skill_id)} done. Up next: #{name(next.skill_id)}."

  defp name(skill_id) do
    case Skills.fetch_skill(skill_id) do
      {:ok, skill} -> skill.name
      :error -> "That step"
    end
  end
end
