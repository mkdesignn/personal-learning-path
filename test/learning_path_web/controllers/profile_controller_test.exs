defmodule LearningPathWeb.ProfileControllerTest do
  use LearningPathWeb.ConnCase, async: true

  alias LearningPath.Profiles.Profile
  alias LearningPath.Repo

  @mysql 5
  @postgres 14

  describe "GET /profiles" do
    test "says so when there are no profiles", %{conn: conn} do
      doc = conn |> get(~p"/profiles") |> html_response(200) |> LazyHTML.from_document()
      assert doc |> LazyHTML.query("#no-profiles") |> Enum.count() == 1
    end

    test "lists every profile with its goal and path progress", %{conn: conn} do
      {:ok, ada} =
        LearningPath.Profiles.create_profile(
          profile_attrs(%{
            "name" => "Ada",
            "goal_kind" => "role",
            "goal_description" => "Backend developer",
            "goal_skill_ids" => [@postgres]
          })
        )

      {:ok, _path} = LearningPath.Paths.create_path(ada)

      {:ok, grace} =
        LearningPath.Profiles.create_profile(
          profile_attrs(%{"name" => "Grace", "goal_skill_ids" => [@postgres]})
        )

      doc = conn |> get(~p"/profiles") |> html_response(200) |> LazyHTML.from_document()

      assert doc |> LazyHTML.query("#profiles > li") |> Enum.count() == 2

      assert doc |> LazyHTML.query("#profile-#{ada.id} [data-goal]") |> LazyHTML.text() =~
               "Backend developer, a role"

      assert doc |> LazyHTML.query("#profile-#{ada.id} [data-progress]") |> LazyHTML.text() =~
               "0%"

      assert doc |> LazyHTML.query("#profile-#{grace.id} [data-progress]") |> LazyHTML.text() =~
               "No path yet"
    end
  end

  test "GET /profiles/new shows the form", %{conn: conn} do
    html = conn |> get(~p"/profiles/new") |> html_response(200)
    doc = LazyHTML.from_document(html)

    assert doc |> LazyHTML.query("#profile-form") |> Enum.count() == 1
    assert doc |> LazyHTML.query("#profile_goal_skill_ids_#{@postgres}") |> Enum.count() == 1
    assert doc |> LazyHTML.query("#profile_known_skill_ids_search") |> Enum.count() == 1

    # One card in each picker.
    assert doc |> LazyHTML.query(~s(img[src="/images/skills/postgresql.svg"])) |> Enum.count() ==
             2

    postgres_cards = ~s([data-terms*="|postgres|"][data-parent="SQL"])
    assert doc |> LazyHTML.query(postgres_cards) |> Enum.count() == 2

    # No level rows until a skill is ticked: the page copies the template row.
    assert doc |> LazyHTML.query("[data-levels-list] [data-level-row]") |> Enum.count() == 0

    assert doc |> LazyHTML.query("#skill-levels template[data-level-template]") |> Enum.count() ==
             1

    assert doc |> LazyHTML.query("#profile_experience_years") |> Enum.count() == 1
    assert doc |> LazyHTML.query("#profile_goal_description") |> Enum.count() == 1

    assert doc
           |> LazyHTML.query(~s(#profile_goal_kind input[type=radio]))
           |> Enum.map(&LazyHTML.attribute(&1, "value"))
           |> List.flatten() ==
             ["role", "project", "stack"]
  end

  test "POST /profiles saves the profile and shows it", %{conn: conn} do
    conn =
      post(conn, ~p"/profiles",
        profile: %{
          name: "Ada",
          experience_years: "6",
          known_skill_ids: ["#{@mysql}"],
          # The form sends a row for every skill; only known skills are kept.
          skill_levels: %{
            "#{@mysql}" => %{level: "advanced", years: "5"},
            "#{@postgres}" => %{level: "beginner", years: ""}
          },
          goal_kind: "role",
          goal_description: "Backend developer at a fintech",
          goal_skill_ids: ["#{@postgres}"]
        }
      )

    assert %{id: id} = redirected_params(conn)
    profile = Repo.get!(Profile, id)
    assert %Profile{name: "Ada", experience_years: 6, goal_kind: :role} = profile
    assert [%{skill_id: @mysql, level: :advanced, years: 5}] = profile.skill_levels

    doc =
      conn
      |> recycle()
      |> get(~p"/profiles/#{id}")
      |> html_response(200)
      |> LazyHTML.from_document()

    assert doc |> LazyHTML.query("#known-skills") |> LazyHTML.text() =~ "MySQL"

    assert doc |> LazyHTML.query("#known-skills [data-level]") |> LazyHTML.text() =~
             "advanced, 5 years"

    assert doc |> LazyHTML.query("#profile-experience") |> LazyHTML.text() =~
             "6 years as a developer"

    assert doc |> LazyHTML.query("#profile-goal [data-goal-kind=role]") |> Enum.count() == 1

    assert doc |> LazyHTML.query("#profile-goal [data-goal-description]") |> LazyHTML.text() ==
             "Backend developer at a fintech"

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

    # Only the ticked skill has a level row.
    assert doc |> LazyHTML.query("[data-levels-list] #level-row-#{@mysql}") |> Enum.count() == 1
    assert doc |> LazyHTML.query("[data-levels-list] [data-level-row]") |> Enum.count() == 1

    # The goal fields that are missing say so.
    assert doc |> LazyHTML.query("#profile_goal_kind") |> LazyHTML.text() =~ "can't be blank"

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

  describe "editing a profile" do
    test "the form is filled in", %{conn: conn} do
      {:ok, profile} =
        LearningPath.Profiles.create_profile(
          profile_attrs(%{
            "known_skill_ids" => [@mysql],
            "skill_levels" => %{"#{@mysql}" => %{"level" => "advanced"}},
            "goal_skill_ids" => [@postgres]
          })
        )

      doc =
        conn
        |> get(~p"/profiles/#{profile}/edit")
        |> html_response(200)
        |> LazyHTML.from_document()

      assert doc
             |> LazyHTML.query(~s(#profile-form input[name="_method"][value="put"]))
             |> Enum.count() == 1

      assert doc |> LazyHTML.query("#profile_known_skill_ids_#{@mysql}[checked]") |> Enum.count() ==
               1

      assert doc
             |> LazyHTML.query(~s(#level-row-#{@mysql} input[value="advanced"][checked]))
             |> Enum.count() == 1

      assert doc |> LazyHTML.query("#cancel-edit") |> Enum.count() == 1
    end

    test "saving rebuilds the path and keeps what is done", %{conn: conn} do
      {:ok, profile} =
        LearningPath.Profiles.create_profile(profile_attrs(%{"goal_skill_ids" => [@postgres]}))

      {:ok, path} = LearningPath.Paths.create_path(profile)
      {:ok, _} = LearningPath.Paths.set_step_done(path, hd(path.steps).id, true)

      conn =
        put(conn, ~p"/profiles/#{profile}",
          profile: %{goal_skill_ids: ["#{@postgres}", "#{@mysql}"], goal_description: "Data work"}
        )

      assert redirected_to(conn) == ~p"/profiles/#{profile}"

      assert Phoenix.Flash.get(conn.assigns.flash, :info) ==
               "Profile saved. Your path changed. Added MySQL. 1 done step kept."

      assert LearningPath.Profiles.get_profile!(profile.id).goal_description == "Data work"
    end

    test "errors show on the form", %{conn: conn} do
      {:ok, profile} =
        LearningPath.Profiles.create_profile(profile_attrs(%{"goal_skill_ids" => [@postgres]}))

      conn = put(conn, ~p"/profiles/#{profile}", profile: %{goal_description: ""})
      doc = conn |> html_response(422) |> LazyHTML.from_document()
      assert doc |> LazyHTML.query("#profile-form") |> LazyHTML.text() =~ "can't be blank"
    end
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
        LearningPath.Profiles.create_profile(
          profile_attrs(%{
            "name" => "Ada",
            "known_skill_ids" => [@mysql],
            "goal_skill_ids" => [@postgres, @kubernetes, @sql]
          })
        )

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
        LearningPath.Profiles.create_profile(
          profile_attrs(%{
            "name" => "Ada",
            "known_skill_ids" => [@mysql],
            "goal_skill_ids" => [@sql]
          })
        )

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
        LearningPath.Profiles.create_profile(
          profile_attrs(%{
            "name" => "Ada",
            "known_skill_ids" => [ids["PostgreSQL"]],
            "goal_skill_ids" => [ids["Express.js"], ids["TypeScript"]]
          })
        )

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

  describe "delete" do
    test "removes the profile with its path and steps", %{conn: conn} do
      {:ok, express} = LearningPath.Skills.find_skill_by_name("Express.js")

      {:ok, profile} =
        LearningPath.Profiles.create_profile(profile_attrs(%{"goal_skill_ids" => [express.id]}))

      {:ok, _path} = LearningPath.Paths.create_path(profile)

      doc =
        conn |> get(~p"/profiles/#{profile}") |> html_response(200) |> LazyHTML.from_document()

      assert doc
             |> LazyHTML.query(~s(#delete-profile[data-method="delete"][data-confirm]))
             |> Enum.count() ==
               1

      conn = delete(conn, ~p"/profiles/#{profile}")
      assert redirected_to(conn) == ~p"/profiles"
      assert Phoenix.Flash.get(conn.assigns.flash, :info) =~ "profile and path were deleted"

      assert LearningPath.Repo.aggregate(LearningPath.Profiles.Profile, :count) == 0
      assert LearningPath.Repo.aggregate(LearningPath.Paths.Path, :count) == 0
      assert LearningPath.Repo.aggregate(LearningPath.Paths.Step, :count) == 0
    end

    test "a profile that is gone shows the 404 page", %{conn: conn} do
      assert_error_sent 404, fn -> delete(conn, ~p"/profiles/999999") end
    end
  end
end
