defmodule LearningPathWeb.DailySessionControllerTest do
  use LearningPathWeb.ConnCase, async: true

  alias LearningPath.Paths
  alias LearningPath.Profiles
  alias LearningPath.Repo
  alias LearningPath.Skills

  setup do
    ids = Enum.map(["Express.js"], &elem(Skills.find_skill_by_name(&1), 1).id)
    {:ok, profile} = Profiles.create_profile(profile_attrs(%{"goal_skill_ids" => ids}))
    {:ok, _path} = Paths.create_path(profile)
    %{profile: profile}
  end

  defp doc(conn, profile) do
    conn
    |> recycle()
    |> get(~p"/profiles/#{profile}/path")
    |> html_response(200)
    |> LazyHTML.from_document()
  end

  test "a weekly pace shows no daily session", %{conn: conn, profile: profile} do
    assert doc(conn, profile) |> LazyHTML.query("#today") |> Enum.count() == 0
  end

  test "the daily pace shows today's 20 minutes, and counts a session", %{
    conn: conn,
    profile: profile
  } do
    conn = put(conn, ~p"/profiles/#{profile}/path", hours_per_week: "daily")

    assert Phoenix.Flash.get(conn.assigns.flash, :info) =~
             "At 20 minutes each workday, you finish"

    page = doc(conn, profile)
    assert page |> LazyHTML.query(~s(#pace-daily[aria-pressed="true"])) |> Enum.count() == 1
    assert page |> LazyHTML.query(~s(#pace-10[aria-pressed="true"])) |> Enum.count() == 0
    today = LazyHTML.query(page, "#today")
    assert today |> LazyHTML.text() =~ "Today's 20 minutes"
    assert today |> LazyHTML.text() =~ "JavaScript, session 1 of 120"

    conn = post(recycle(conn), ~p"/profiles/#{profile}/path/session")
    assert Phoenix.Flash.get(conn.assigns.flash, :info) =~ "Session done. The next one is"

    today = doc(conn, profile) |> LazyHTML.query("#today")
    assert today |> LazyHTML.attribute("data-done-today") == ["true"]
    assert today |> LazyHTML.text() =~ "session 2 of 120"
  end

  test "coming back after missed days says so, with no catching up", %{
    conn: conn,
    profile: profile
  } do
    path = Paths.get_path_for_profile!(profile)
    {:ok, path} = Paths.set_pace(path, "daily")
    # The last session was two weeks ago: at least eight workdays missed.
    last = Date.add(Date.utc_today(), -14)
    path |> Ecto.Changeset.change(last_session_on: last) |> Repo.update!()

    missed = doc(conn, profile) |> LazyHTML.query("#missed-days") |> LazyHTML.text()
    assert missed =~ "Welcome back."
    assert missed =~ "There is nothing to catch up on"
    assert missed =~ "Your finish date moved from"
  end
end
