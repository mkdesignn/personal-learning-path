defmodule LearningPathWeb.StudyPlanController do
  @moduledoc """
  Asks for a study plan for one step. The language model (Gemini) writes it
  when it can; when it can't, the plan comes from the skill graph and the
  message says so.
  """
  use LearningPathWeb, :controller

  alias LearningPath.LLM
  alias LearningPath.Paths
  alias LearningPath.Profiles
  alias LearningPath.Skills
  alias LearningPath.StudyPlans

  def create(conn, %{"profile_id" => profile_id, "path_step_id" => step_id}) do
    profile = Profiles.get_profile!(profile_id)
    path = Paths.get_path_for_profile!(profile)

    with {step_id, ""} <- Integer.parse(step_id),
         {:ok, step, source} <- StudyPlans.create_plan(profile, path, step_id) do
      conn
      |> put_flash(:info, message(step, source))
      |> redirect(to: ~p"/profiles/#{profile}/path?plan=#{step.position}")
    else
      _ ->
        conn
        |> put_flash(:error, "That step is not on this path.")
        |> redirect(to: ~p"/profiles/#{profile}/path")
    end
  end

  defp message(step, :gemini), do: "Study plan for #{name(step)} ready."

  defp message(_step, {:fallback, :no_api_key}),
    do: "#{LLM.name()} is not set up here, so this plan was built from the skill graph."

  defp message(_step, {:fallback, :timeout}),
    do:
      "#{LLM.name()} took too long, so this plan was built from the skill graph. You can ask again."

  defp message(_step, {:fallback, _reason}),
    do:
      "#{LLM.name()} could not write a plan just now, so this one was built from the skill graph. You can ask again."

  defp name(step), do: Skills.name(step.skill_id) || "this step"
end
