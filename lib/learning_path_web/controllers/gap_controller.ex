defmodule LearningPathWeb.GapController do
  @moduledoc """
  Adds a skill to a profile's gaps, or takes one off. Either can change the
  path, so the path is rebuilt (keeping done steps) and the message says how.
  """
  use LearningPathWeb, :controller

  alias LearningPath.Paths
  alias LearningPath.Profiles
  alias LearningPath.Skills
  alias LearningPathWeb.PathHTML

  def create(conn, %{"profile_id" => profile_id} = params) do
    profile = Profiles.get_profile!(profile_id)

    with {:ok, skill} <- fetch_skill(params["skill_id"]),
         {:ok, profile} <- Profiles.add_goal_skill(profile, skill.id),
         {:ok, _path, change} <- Paths.sync_path(profile) do
      done(conn, profile, PathHTML.change_message("#{skill.name} added to your goals.", change))
    else
      :error ->
        failed(conn, profile, "Pick a skill to add.")

      {:error, changeset} ->
        failed(conn, profile, "It could not be added: #{reason(changeset)}.")
    end
  end

  def delete(conn, %{"profile_id" => profile_id, "id" => skill_id}) do
    profile = Profiles.get_profile!(profile_id)

    with {:ok, skill} <- fetch_skill(skill_id),
         {:ok, profile, how} <- Profiles.remove_gap(profile, skill.id),
         {:ok, _path, change} <- Paths.sync_path(profile) do
      done(conn, profile, PathHTML.change_message(removed_text(skill, how), change))
    else
      {:error, :last_goal} ->
        failed(conn, profile, "Keep at least one goal. Add another goal first.")

      {:error, %Ecto.Changeset{} = changeset} ->
        failed(conn, profile, "It could not be removed: #{reason(changeset)}.")

      _ ->
        failed(conn, profile, "That skill is not one of your gaps.")
    end
  end

  defp removed_text(skill, :goal_removed), do: "#{skill.name} removed from your goals."
  defp removed_text(skill, :marked_known), do: "#{skill.name} moved to the skills you know."

  defp fetch_skill(id) when is_binary(id) do
    with {id, ""} <- Integer.parse(id),
         {:ok, skill} <- Skills.fetch_skill(id),
         do: {:ok, skill},
         else: (_ -> :error)
  end

  defp fetch_skill(_id), do: :error

  # The first error on the changeset, in words, like "you already know MySQL".
  defp reason(changeset) do
    changeset
    |> Ecto.Changeset.traverse_errors(fn {message, _opts} -> message end)
    |> Enum.flat_map(fn {_field, messages} -> List.wrap(messages) end)
    |> Enum.find("the profile is not valid", &is_binary/1)
  end

  # `changed` tells the page not to draw the line in again.
  defp done(conn, profile, message) do
    conn
    |> put_flash(:info, message)
    |> redirect(to: ~p"/profiles/#{profile}?changed=1")
  end

  defp failed(conn, profile, message) do
    conn
    |> put_flash(:error, message)
    |> redirect(to: ~p"/profiles/#{profile}?changed=1")
  end
end
