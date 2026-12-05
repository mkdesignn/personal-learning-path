defmodule LearningPathWeb.DebateController do
  @moduledoc """
  You say why you want to start a locked step first, and the agent argues
  back (see `LearningPath.Debates`). When the language model can't answer,
  the reply comes from the skill graph and the message says so.
  """
  use LearningPathWeb, :controller

  alias LearningPath.Debates
  alias LearningPath.LLM
  alias LearningPath.Paths
  alias LearningPath.Profiles
  alias LearningPath.Skills

  def create(conn, %{"profile_id" => profile_id, "path_step_id" => step_id} = params) do
    profile = Profiles.get_profile!(profile_id)
    path = Paths.get_path_for_profile!(profile)
    position = position(path, step_id)

    with {step_id, ""} <- Integer.parse(step_id),
         {:ok, step, source} <- Debates.argue(profile, path, step_id, params["reason"]) do
      conn
      |> put_flash(:info, message(step, source))
      |> redirect(to: ~p"/profiles/#{profile}/path?debate=#{step.position}")
    else
      {:error, :no_reason} ->
        conn
        |> put_flash(:error, "Say why you want to start it first, in up to 500 characters.")
        |> redirect(to: ~p"/profiles/#{profile}/path?debate=#{position}")

      {:error, :not_locked} ->
        conn
        |> put_flash(:info, "That step is open already, so there is nothing to argue about.")
        |> redirect(to: ~p"/profiles/#{profile}/path?step=#{position}")

      _ ->
        conn
        |> put_flash(:error, "That step is not on this path.")
        |> redirect(to: ~p"/profiles/#{profile}/path")
    end
  end

  defp position(path, step_id) do
    case Enum.find(path.steps, &(to_string(&1.id) == step_id)) do
      nil -> 1
      step -> step.position
    end
  end

  defp message(step, :gemini) do
    if step.debate["verdict"] == "agree",
      do: "#{LLM.name()} thinks you can start #{name(step)} now.",
      else: "#{LLM.name()} thinks #{name(step)} should wait. Read why below."
  end

  defp message(_step, {:fallback, :no_api_key}),
    do: "#{LLM.name()} is not set up here, so this answer comes from the skill graph."

  defp message(_step, {:fallback, _reason}),
    do:
      "#{LLM.name()} could not answer just now, so this one comes from the skill graph. You can ask again."

  defp name(step), do: Skills.name(step.skill_id) || "this step"
end
