defmodule LearningPathWeb.StudyPlanControllerTest do
  use LearningPathWeb.ConnCase, async: true

  # Failed Gemini calls log a warning, and the crash test logs a crash report.
  @moduletag :capture_log

  alias LearningPath.Paths
  alias LearningPath.Profiles
  alias LearningPath.Skills

  @plan %{
    "summary" => "Node.js runs the JavaScript you know on a server.",
    "focus" => ["The event loop", "Modules and npm", "Files and streams"],
    "project" => "A small tool that renames files.",
    "done_when" => "You can build a small HTTP server on your own."
  }

  setup do
    ids = fn names -> Enum.map(names, &elem(Skills.find_skill_by_name(&1), 1).id) end

    {:ok, profile} =
      Profiles.create_profile(
        profile_attrs(%{
          "name" => "Ada",
          "known_skill_ids" => ids.(["PHP"]),
          "goal_skill_ids" => ids.(["Express.js"])
        })
      )

    {:ok, path} = Paths.create_path(profile)
    %{profile: profile, node: Enum.at(path.steps, 1)}
  end

  defp ask(conn, profile, step) do
    conn = post(conn, ~p"/profiles/#{profile}/path/steps/#{step.id}/plan")
    assert redirected_to(conn) == ~p"/profiles/#{profile}/path?plan=#{step.position}"
    conn
  end

  defp open_plan(conn, profile, step) do
    conn
    |> recycle()
    |> get(~p"/profiles/#{profile}/path?plan=#{step.position}")
    |> html_response(200)
    |> LazyHTML.from_document()
    |> LazyHTML.query("#plan-#{step.position}[open]")
  end

  test "shows Gemini's plan under the step", %{conn: conn, profile: profile, node: node} do
    Req.Test.stub(LearningPath.LLM.Gemini, fn conn ->
      Req.Test.json(conn, %{
        "candidates" => [%{"content" => %{"parts" => [%{"text" => Jason.encode!(@plan)}]}}]
      })
    end)

    conn = ask(conn, profile, node)
    assert Phoenix.Flash.get(conn.assigns.flash, :info) == "Study plan for Node.js ready."

    plan = open_plan(conn, profile, node)
    assert plan |> LazyHTML.attribute("data-source") == ["gemini"]

    ai = LazyHTML.query(plan, ~s([data-pane="ai"]))
    assert ai |> LazyHTML.query("[data-plan-summary]") |> LazyHTML.text() =~ "runs the JavaScript"
    assert ai |> LazyHTML.query("li") |> Enum.count() == 3

    # The plan without AI is there to compare, built from the skill graph.
    assert plan |> LazyHTML.query("#compare-#{node.position}-graph") |> Enum.count() == 1

    assert plan |> LazyHTML.query(~s([data-pane="graph"] [data-plan-summary])) |> LazyHTML.text() =~
             "Node.js"

    # Gemini's plan doesn't offer to ask again.
    assert plan |> LazyHTML.query("#plan-step-#{node.position}") |> Enum.count() == 0
  end

  test "a plan from the skill graph has nothing to compare", %{
    conn: conn,
    profile: profile,
    node: node
  } do
    Req.Test.stub(LearningPath.LLM.Gemini, &Req.Test.transport_error(&1, :timeout))
    conn = ask(conn, profile, node)
    plan = open_plan(conn, profile, node)

    assert plan |> LazyHTML.query("[data-compare-input]") |> Enum.count() == 0
    assert plan |> LazyHTML.query(~s([data-pane="graph"])) |> Enum.count() == 0
  end

  test "still shows a plan when Gemini fails, and says so", %{
    conn: conn,
    profile: profile,
    node: node
  } do
    Req.Test.stub(LearningPath.LLM.Gemini, &Req.Test.transport_error(&1, :timeout))

    conn = ask(conn, profile, node)

    assert Phoenix.Flash.get(conn.assigns.flash, :info) ==
             "Gemini took too long, so this plan was built from the skill graph. You can ask again."

    plan = open_plan(conn, profile, node)
    assert plan |> LazyHTML.attribute("data-source") == ["fallback"]

    assert plan |> LazyHTML.query("[data-plan-summary]") |> LazyHTML.text() =~
             "Node.js builds on JavaScript"

    assert plan |> LazyHTML.query("#plan-step-#{node.position}") |> Enum.count() == 1

    # The line is not drawn in again on the way back.
    doc =
      conn
      |> recycle()
      |> get(~p"/profiles/#{profile}/path?plan=#{node.position}")
      |> html_response(200)

    refute doc =~ "data-animate"
  end

  test "an unknown step sends you back to the path", %{conn: conn, profile: profile} do
    conn = post(conn, ~p"/profiles/#{profile}/path/steps/0/plan")
    assert redirected_to(conn) == ~p"/profiles/#{profile}/path"
    assert Phoenix.Flash.get(conn.assigns.flash, :error) == "That step is not on this path."
  end
end
