defmodule LearningPathWeb.ProfileController do
  use LearningPathWeb, :controller

  alias LearningPath.Paths
  alias LearningPath.Profiles
  alias LearningPath.Profiles.Profile
  alias LearningPath.Skills
  alias LearningPath.Skills.GapAnalysis

  def new(conn, _params) do
    render_form(conn, Profiles.change_profile(%Profile{}))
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
        |> render_form(changeset)
    end
  end

  def show(conn, %{"id" => id}) do
    profile = Profiles.get_profile!(id)
    gaps = Profiles.analyze_gaps(profile)
    path = Paths.get_path_for_profile(profile)

    render(conn, :show,
      page_title: profile.name,
      profile: profile,
      known_skills: skills_for(profile.known_skill_ids),
      goal_count: length(skills_for(profile.goal_skill_ids)),
      gaps: gaps,
      gap_tree: GapAnalysis.tree(gaps),
      path: path,
      path_percent: path && Paths.progress(path).percent
    )
  end

  defp render_form(conn, changeset) do
    render(conn, :new,
      page_title: "New profile",
      form: Phoenix.Component.to_form(changeset),
      levels:
        changeset
        |> Ecto.Changeset.get_field(:skill_levels)
        |> Map.new(&{&1.skill_id, &1}),
      skills: Skills.list_skills()
    )
  end

  defp skills_for(ids) do
    for id <- ids, {:ok, skill} <- [Skills.fetch_skill(id)], do: skill
  end
end
