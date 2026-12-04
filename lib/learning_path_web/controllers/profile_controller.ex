defmodule LearningPathWeb.ProfileController do
  use LearningPathWeb, :controller

  alias LearningPath.Paths
  alias LearningPath.Profiles
  alias LearningPath.Profiles.Profile
  alias LearningPath.Skills
  alias LearningPath.Skills.GapAnalysis
  alias LearningPathWeb.PathHTML

  def index(conn, _params) do
    render(conn, :index, page_title: "Profiles", profiles: Profiles.list_profiles())
  end

  def new(conn, _params) do
    render_form(conn, Profiles.change_profile(%Profile{}), nil)
  end

  def create(conn, %{"profile" => profile_params}) do
    case Profiles.create_profile(profile_params) do
      {:ok, profile} ->
        conn
        |> put_flash(:info, "Profile saved.")
        |> redirect(to: ~p"/profiles/#{profile}")

      {:error, changeset} ->
        conn
        |> put_status(:unprocessable_entity)
        |> render_form(changeset, nil)
    end
  end

  def edit(conn, %{"id" => id}) do
    profile = Profiles.get_profile!(id)
    render_form(conn, Profiles.change_profile(profile), profile)
  end

  # Saving can change the gaps, so the path (if there is one) is rebuilt,
  # keeping the steps already done, and the message says what changed.
  def delete(conn, %{"id" => id}) do
    profile = Profiles.get_profile!(id)
    {:ok, _profile} = Profiles.delete_profile(profile)

    conn
    |> put_flash(:info, "#{profile.name}'s profile and path were deleted.")
    |> redirect(to: ~p"/profiles")
  end

  def update(conn, %{"id" => id, "profile" => profile_params}) do
    profile = Profiles.get_profile!(id)

    with {:ok, profile} <- Profiles.update_profile(profile, profile_params),
         {:ok, _path, change} <- Paths.sync_path(profile) do
      conn
      |> put_flash(:info, PathHTML.change_message("Profile saved.", change))
      |> redirect(to: ~p"/profiles/#{profile}")
    else
      {:error, %Ecto.Changeset{} = changeset} ->
        conn
        |> put_status(:unprocessable_entity)
        |> render_form(changeset, profile)
    end
  end

  def show(conn, %{"id" => id}) do
    profile = Profiles.get_profile!(id)
    gaps = Profiles.analyze_gaps(profile)
    path = Paths.get_path_for_profile(profile)

    render(conn, :show,
      page_title: profile.name,
      profile: profile,
      known_skills: Skills.fetch_skills(profile.known_skill_ids),
      goal_count: length(Skills.fetch_skills(profile.goal_skill_ids)),
      gaps: gaps,
      gap_tree: GapAnalysis.tree(gaps),
      path: path,
      path_percent: path && Paths.progress(path).percent,
      addable_skills: addable_skills(profile, gaps),
      # Coming back from adding or removing a gap: don't draw the line in again.
      animate?: is_nil(conn.params["changed"])
    )
  end

  defp render_form(conn, changeset, nil) do
    render_form(conn, changeset,
      page_title: "New profile",
      heading: "Your skill profile",
      subheading: "Tell us where you are now and where you want to go.",
      action: ~p"/profiles",
      method: "post",
      submit_label: "Save profile",
      cancel_to: nil
    )
  end

  defp render_form(conn, changeset, %Profile{} = profile) do
    render_form(conn, changeset,
      page_title: "Edit #{profile.name}",
      heading: "Edit your profile",
      subheading: "If your path changes, the steps you have done stay done.",
      action: ~p"/profiles/#{profile}",
      method: "put",
      submit_label: "Save changes",
      cancel_to: ~p"/profiles/#{profile}"
    )
  end

  defp render_form(conn, changeset, assigns) when is_list(assigns) do
    levels =
      changeset
      |> Ecto.Changeset.get_field(:skill_levels)
      |> Map.new(&{&1.skill_id, &1})

    render(
      conn,
      :profile_form,
      assigns ++
        [
          form: Phoenix.Component.to_form(changeset),
          levels: levels,
          skills: Skills.list_skills()
        ]
    )
  end

  # Skills that could be added as a goal: not known, not a goal, not missing.
  defp addable_skills(profile, gaps) do
    taken =
      MapSet.new(
        profile.known_skill_ids ++
          profile.goal_skill_ids ++
          Enum.map(gaps.missing, & &1.skill.id) ++ Enum.map(gaps.covered, & &1.id)
      )

    Enum.reject(Skills.list_skills(), &MapSet.member?(taken, &1.id))
  end
end
