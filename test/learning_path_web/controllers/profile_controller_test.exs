defmodule LearningPathWeb.ProfileControllerTest do
  use LearningPathWeb.ConnCase, async: true

  alias LearningPath.Profiles.Profile
  alias LearningPath.Repo

  @mysql 5
  @postgres 14

  test "GET /profiles/new shows the form", %{conn: conn} do
    html = conn |> get(~p"/profiles/new") |> html_response(200)
    doc = LazyHTML.from_document(html)

    assert doc |> LazyHTML.query("#profile-form") |> Enum.count() == 1
    assert doc |> LazyHTML.query("#profile_goal_skill_ids_#{@postgres}") |> Enum.count() == 1
    assert doc |> LazyHTML.query("#profile_known_skill_ids_search") |> Enum.count() == 1

    assert doc |> LazyHTML.query(~s(img[src="/images/skills/postgresql.svg"])) |> Enum.count() ==
             2

    postgres_cards = ~s([data-terms*="|postgres|"][data-parent="SQL"])
    assert doc |> LazyHTML.query(postgres_cards) |> Enum.count() == 2
  end

  test "POST /profiles saves the profile and shows it", %{conn: conn} do
    conn =
      post(conn, ~p"/profiles",
        profile: %{
          name: "Ada",
          known_skill_ids: ["#{@mysql}"],
          goal_skill_ids: ["#{@postgres}"]
        }
      )

    assert %{id: id} = redirected_params(conn)
    assert %Profile{name: "Ada"} = Repo.get!(Profile, id)

    doc =
      conn
      |> recycle()
      |> get(~p"/profiles/#{id}")
      |> html_response(200)
      |> LazyHTML.from_document()

    assert doc |> LazyHTML.query("#known-skills") |> LazyHTML.text() =~ "MySQL"
    assert doc |> LazyHTML.query("#profile-line [data-goal]") |> LazyHTML.text() =~ "PostgreSQL"
  end

  test "POST /profiles with no goal shows the error and keeps the choices", %{conn: conn} do
    conn = post(conn, ~p"/profiles", profile: %{name: "Ada", known_skill_ids: ["#{@mysql}"]})

    doc = conn |> html_response(422) |> LazyHTML.from_document()

    assert doc |> LazyHTML.query("#profile_goal_skill_ids") |> LazyHTML.text() =~
             "pick at least one goal skill"

    assert doc |> LazyHTML.query("#profile_known_skill_ids_#{@mysql}[checked]") |> Enum.count() ==
             1

    assert Repo.aggregate(Profile, :count) == 0
  end

  test "POST /profiles with a goal you already know is refused", %{conn: conn} do
    conn =
      post(conn, ~p"/profiles",
        profile: %{name: "Ada", known_skill_ids: ["#{@mysql}"], goal_skill_ids: ["#{@mysql}"]}
      )

    doc = conn |> html_response(422) |> LazyHTML.from_document()

    assert doc |> LazyHTML.query("#profile_goal_skill_ids") |> LazyHTML.text() =~
             "you already know MySQL"

    assert doc
           |> LazyHTML.query(~s(#profile_goal_skill_ids[data-excludes="profile_known_skill_ids"]))
           |> Enum.count() == 1
  end
end
