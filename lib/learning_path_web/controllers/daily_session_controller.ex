defmodule LearningPathWeb.DailySessionController do
  @moduledoc """
  "Done for today" at the daily pace: counts one session on the next step
  (see `LearningPath.Paths.Daily`).
  """
  use LearningPathWeb, :controller

  alias LearningPath.Paths
  alias LearningPath.Paths.Daily
  alias LearningPath.Profiles
  alias LearningPath.Skills
  alias LearningPathWeb.PathHTML

  def create(conn, %{"profile_id" => profile_id}) do
    profile = Profiles.get_profile!(profile_id)
    path = Paths.get_path_for_profile!(profile)
    today = Date.utc_today()
    step = Paths.progress(path).next_step

    case Paths.log_session(path, today) do
      {:ok, path, result} ->
        conn
        |> put_flash(:info, message(result, step, Paths.progress(path), today))
        |> redirect(to: ~p"/profiles/#{profile}/path?step=#{step.position}")

      {:error, :path_done} ->
        conn
        |> put_flash(:info, "Every step is done already.")
        |> redirect(to: ~p"/profiles/#{profile}/path")
    end
  end

  defp message(:session_done, _step, _progress, today),
    do: "Session done. The next one is #{next_day(today)}."

  defp message(:step_done, step, %{next_step: nil}, _today),
    do: "That was the last session for #{Skills.name(step.skill_id)}. Path complete."

  defp message(:step_done, step, %{next_step: next}, today),
    do:
      "That was the last session for #{Skills.name(step.skill_id)}, so it is done. " <>
        "Next up, #{next_day(today)}: #{Skills.name(next.skill_id)}."

  defp next_day(today) do
    next = Daily.next_workday(today)
    if Date.diff(next, today) == 1, do: "tomorrow", else: "on #{PathHTML.day_text(next)}"
  end
end
