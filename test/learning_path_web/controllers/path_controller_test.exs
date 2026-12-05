defmodule LearningPathWeb.PathControllerTest do
  use LearningPathWeb.ConnCase, async: true

  alias LearningPath.Paths
  alias LearningPath.Paths.Path
  alias LearningPath.Profiles
  alias LearningPath.Repo
  alias LearningPath.Skills

  defp id(name) do
    {:ok, skill} = Skills.find_skill_by_name(name)
    skill.id
  end

  defp profile(known, goals) do
    {:ok, profile} =
      Profiles.create_profile(
        profile_attrs(%{
          "name" => "Ada",
          "known_skill_ids" => Enum.map(known, &id/1),
          "goal_skill_ids" => Enum.map(goals, &id/1)
        })
      )

    profile
  end

  defp doc(conn), do: conn |> html_response(200) |> LazyHTML.from_document()

  test "the profile page offers to build the path", %{conn: conn} do
    profile = profile(["MySQL"], ["PostgreSQL"])
    doc = conn |> get(~p"/profiles/#{profile}") |> doc()

    assert doc |> LazyHTML.query("#build-path-form") |> Enum.count() == 1
    assert doc |> LazyHTML.query("#open-path") |> Enum.count() == 0
  end

  test "POST builds the path and shows its steps with hours", %{conn: conn} do
    profile = profile(["MySQL"], ["Express.js", "PostgreSQL"])

    conn = post(conn, ~p"/profiles/#{profile}/path")
    assert redirected_to(conn) == ~p"/profiles/#{profile}/path"
    assert %Path{} = Paths.get_path_for_profile(profile)

    doc = conn |> recycle() |> get(~p"/profiles/#{profile}/path") |> doc()

    names =
      doc
      |> LazyHTML.query("#path-line [data-step] [data-skill-name]")
      |> Enum.map(&String.trim(LazyHTML.text(&1)))

    assert names == ["JavaScript", "Node.js", "Express.js", "PostgreSQL"]

    hours =
      doc
      |> LazyHTML.query("#path-line [data-hours]")
      |> Enum.map(&String.trim(LazyHTML.text(&1)))

    assert hours == ["40 h", "25 h", "15 h", "15 h"]

    assert doc |> LazyHTML.query("#path-summary") |> LazyHTML.text() =~
             "Up next: JavaScript. About 95 hours to go"

    assert doc |> LazyHTML.query("#progress-percent") |> LazyHTML.text() == "0%"
    assert doc |> LazyHTML.query("#path-line") |> LazyHTML.text() =~ "Similar to MySQL"
  end

  test "once built, the profile page links to the path", %{conn: conn} do
    profile = profile([], ["TypeScript"])
    {:ok, _} = Paths.create_path(profile)

    doc = conn |> get(~p"/profiles/#{profile}") |> doc()

    assert doc
           |> LazyHTML.query(~s(#open-path[href="/profiles/#{profile.id}/path"]))
           |> Enum.count() == 1
  end

  test "nothing to learn sends you back with a message", %{conn: conn} do
    profile = profile(["MySQL"], ["SQL"])

    conn = post(conn, ~p"/profiles/#{profile}/path")
    assert redirected_to(conn) == ~p"/profiles/#{profile}"
    assert Phoenix.Flash.get(conn.assigns.flash, :error) =~ "nothing to put on a path"
    assert Repo.aggregate(Path, :count) == 0
  end

  test "opening a path that was never built goes back to the profile", %{conn: conn} do
    profile = profile([], ["TypeScript"])

    conn = get(conn, ~p"/profiles/#{profile}/path")
    assert redirected_to(conn) == ~p"/profiles/#{profile}"
  end

  describe "progress" do
    defp step_id(path, name) do
      Enum.find(path.steps, &(&1.skill_id == id(name))).id
    end

    defp status(doc, position) do
      doc |> LazyHTML.query("#step-#{position}") |> LazyHTML.attribute("data-status") |> hd()
    end

    test "marking a step done moves you on and opens the next step", %{conn: conn} do
      profile = profile([], ["Express.js"])
      {:ok, path} = Paths.create_path(profile)

      conn =
        put(conn, ~p"/profiles/#{profile}/path/steps/#{step_id(path, "JavaScript")}",
          done: "true"
        )

      assert redirected_to(conn) == ~p"/profiles/#{profile}/path?step=1"
      assert Phoenix.Flash.get(conn.assigns.flash, :info) == "JavaScript done. Up next: Node.js."

      doc = conn |> recycle() |> get(~p"/profiles/#{profile}/path?step=1") |> doc()
      assert {status(doc, 1), status(doc, 2), status(doc, 3)} == {"done", "next", "locked"}
      assert doc |> LazyHTML.query("#progress-percent") |> LazyHTML.text() == "50%"
      assert doc |> LazyHTML.query("#undo-step-1") |> Enum.count() == 1
      assert doc |> LazyHTML.query("#done-step-2") |> Enum.count() == 1
      assert doc |> LazyHTML.query("#done-step-3") |> Enum.count() == 0

      # Coming back from a tick, the line is not drawn in again.
      assert doc |> LazyHTML.query("#path-line[data-animate]") |> Enum.count() == 0
    end

    test "a locked step can't be marked done", %{conn: conn} do
      profile = profile([], ["Express.js"])
      {:ok, path} = Paths.create_path(profile)

      conn =
        put(conn, ~p"/profiles/#{profile}/path/steps/#{step_id(path, "Express.js")}",
          done: "true"
        )

      assert Phoenix.Flash.get(conn.assigns.flash, :error) ==
               "Finish the step it builds on first."

      assert Paths.progress(Paths.get_path_for_profile(profile)).done_steps == 0
    end

    test "the profile page shows how far the path is", %{conn: conn} do
      profile = profile([], ["TypeScript"])
      {:ok, path} = Paths.create_path(profile)
      {:ok, _} = Paths.set_step_done(path, step_id(path, "JavaScript"), true)

      doc = conn |> get(~p"/profiles/#{profile}") |> doc()
      assert doc |> LazyHTML.query("#open-path") |> LazyHTML.text() =~ "%"
    end
  end

  describe "pace and the end of the path" do
    test "picking a pace saves it and shows the new finish date", %{conn: conn} do
      profile = profile([], ["Express.js"])
      {:ok, _path} = Paths.create_path(profile)

      conn = put(conn, ~p"/profiles/#{profile}/path", hours_per_week: "20")
      assert redirected_to(conn) == ~p"/profiles/#{profile}/path?pace=1"

      assert Phoenix.Flash.get(conn.assigns.flash, :info) =~
               "At 20 hours a week, you finish around"

      assert Paths.get_path_for_profile(profile).hours_per_week == 20

      doc = conn |> recycle() |> get(~p"/profiles/#{profile}/path?pace=1") |> doc()
      assert doc |> LazyHTML.query(~s(#pace-20[aria-pressed="true"])) |> Enum.count() == 1
      # 80 hours at 20 a week.
      assert doc |> LazyHTML.query("#finish-date") |> LazyHTML.text() =~ "in about 4 weeks"
    end

    test "a pace that isn't offered is refused", %{conn: conn} do
      profile = profile([], ["Express.js"])
      {:ok, _path} = Paths.create_path(profile)

      conn = put(conn, ~p"/profiles/#{profile}/path", hours_per_week: "1000")
      assert Phoenix.Flash.get(conn.assigns.flash, :error) =~ "5, 10 or 20 hours a week"
      assert Paths.get_path_for_profile(profile).hours_per_week == 10
    end

    test "a finished path says what was done", %{conn: conn} do
      profile = profile([], ["TypeScript"])
      {:ok, path} = Paths.create_path(profile)

      Enum.reduce(path.steps, path, fn step, path ->
        {:ok, path} = Paths.set_step_done(path, step.id, true)
        path
      end)

      doc = conn |> get(~p"/profiles/#{profile}/path") |> doc()
      text = doc |> LazyHTML.query("#path-complete") |> LazyHTML.text()
      assert text =~ "You learned 2 skills in 1 day, about 65 hours of work."
      assert text =~ "That covers your goal: Move to the JavaScript stack."
      assert doc |> LazyHTML.query("#pace-form") |> Enum.count() == 0
    end
  end
end
