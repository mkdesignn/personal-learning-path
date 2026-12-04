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
      Profiles.create_profile(%{
        "name" => "Ada",
        "known_skill_ids" => Enum.map(known, &id/1),
        "goal_skill_ids" => Enum.map(goals, &id/1)
      })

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
      |> Enum.map(&LazyHTML.text/1)

    assert names == ["JavaScript", "Node.js", "Express.js", "PostgreSQL"]

    hours =
      doc
      |> LazyHTML.query("#path-line [data-hours]")
      |> Enum.map(&String.trim(LazyHTML.text(&1)))

    assert hours == ["40 h", "25 h", "15 h", "15 h"]

    assert doc |> LazyHTML.query("#path-summary") |> LazyHTML.text() =~ "4 steps, about 95 hours"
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
end
