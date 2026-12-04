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

    assert doc
           |> LazyHTML.query(~s(#profile-line [data-gap][data-kind="goal"]))
           |> LazyHTML.text() =~
             "PostgreSQL"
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

  describe "GET /profiles/:id shows the gap analysis" do
    @sql 92
    @kubernetes 88

    defp gap_names(doc, selector) do
      doc
      |> LazyHTML.query(selector <> " [data-skill-name]")
      |> Enum.map(&String.trim(LazyHTML.text(&1)))
    end

    test "missing skills in order, with why each is needed and what it builds on", %{conn: conn} do
      {:ok, profile} =
        LearningPath.Profiles.create_profile(%{
          "name" => "Ada",
          "known_skill_ids" => [@mysql],
          "goal_skill_ids" => [@postgres, @kubernetes, @sql]
        })

      doc =
        conn |> get(~p"/profiles/#{profile}") |> html_response(200) |> LazyHTML.from_document()

      assert gap_names(doc, "#profile-line [data-gap]") == ["PostgreSQL", "DevOps", "Kubernetes"]
      assert gap_names(doc, ~s(#profile-line [data-gap][data-kind="prerequisite"])) == ["DevOps"]

      line = doc |> LazyHTML.query("#profile-line") |> LazyHTML.text()
      assert line =~ "Similar to MySQL, which you know"
      assert line =~ "Needed first for Kubernetes"
      assert doc |> LazyHTML.query("#covered-goals") |> LazyHTML.text() =~ "SQL"
      assert doc |> LazyHTML.query("#profile-summary") |> LazyHTML.text() =~ "3 skills to learn"
    end

    test "says so when every goal is already covered", %{conn: conn} do
      {:ok, profile} =
        LearningPath.Profiles.create_profile(%{
          "name" => "Ada",
          "known_skill_ids" => [@mysql],
          "goal_skill_ids" => [@sql]
        })

      doc =
        conn |> get(~p"/profiles/#{profile}") |> html_response(200) |> LazyHTML.from_document()

      assert doc |> LazyHTML.query("#profile-line [data-gap]") |> Enum.count() == 0
      assert doc |> LazyHTML.query("#profile-summary") |> LazyHTML.text() =~ "You already cover"
    end

    test "draws each missing skill under the one it builds on", %{conn: conn} do
      names = ~w(JavaScript Express.js TypeScript PostgreSQL)

      ids =
        for name <- names, into: %{} do
          {:ok, skill} = LearningPath.Skills.find_skill_by_name(name)
          {name, skill.id}
        end

      {:ok, profile} =
        LearningPath.Profiles.create_profile(%{
          "name" => "Ada",
          "known_skill_ids" => [ids["PostgreSQL"]],
          "goal_skill_ids" => [ids["Express.js"], ids["TypeScript"]]
        })

      doc =
        conn |> get(~p"/profiles/#{profile}") |> html_response(200) |> LazyHTML.from_document()

      rows = LazyHTML.query(doc, "#profile-line [data-gap]")

      depths =
        Enum.map(rows, fn row ->
          {row |> LazyHTML.query("[data-skill-name]") |> LazyHTML.text() |> String.trim(),
           row |> LazyHTML.attribute("data-depth") |> hd()}
        end)

      assert depths == [
               {"JavaScript", "0"},
               {"Node.js", "1"},
               {"Express.js", "2"},
               {"TypeScript", "1"}
             ]

      assert doc |> LazyHTML.query("#start-here") |> Enum.count() == 1

      reasons =
        doc
        |> LazyHTML.query("#profile-line [data-gap] [data-reason]")
        |> Enum.map(&String.trim(LazyHTML.text(&1)))

      assert "Needed first for Node.js and TypeScript" in reasons
    end
  end
end
