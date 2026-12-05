defmodule LearningPathWeb.DebateControllerTest do
  use LearningPathWeb.ConnCase, async: true

  # Failed Gemini calls log a warning.
  @moduletag :capture_log

  alias LearningPath.Paths
  alias LearningPath.Profiles
  alias LearningPath.Skills

  @disagree %{
    "verdict" => "disagree",
    "reply" => "Express routes are Node.js code. Learn the event loop first.",
    "points" => ["Async errors will stop you in week one", "Node.js is only 25 hours"]
  }

  setup do
    id = &elem(Skills.find_skill_by_name(&1), 1).id

    {:ok, profile} =
      Profiles.create_profile(
        profile_attrs(%{
          "known_skill_ids" => [id.("PHP")],
          "goal_skill_ids" => [id.("Express.js")]
        })
      )

    {:ok, path} = Paths.create_path(profile)
    %{profile: profile, express: Enum.find(path.steps, &(&1.skill_id == id.("Express.js")))}
  end

  defp gemini_answers(json) do
    Req.Test.stub(LearningPath.LLM.Gemini, fn conn ->
      Req.Test.json(conn, %{
        "candidates" => [%{"content" => %{"parts" => [%{"text" => Jason.encode!(json)}]}}]
      })
    end)
  end

  defp argue(conn, profile, step, reason) do
    post(conn, ~p"/profiles/#{profile}/path/steps/#{step.id}/debate", %{"reason" => reason})
  end

  defp debate_on_page(conn, profile, step) do
    conn
    |> recycle()
    |> get(~p"/profiles/#{profile}/path?debate=#{step.position}")
    |> html_response(200)
    |> LazyHTML.from_document()
    |> LazyHTML.query("#debate-#{step.position}")
  end

  test "a locked step offers to argue about the order", %{conn: conn, profile: p, express: e} do
    debate = debate_on_page(conn, p, e)
    assert debate |> LazyHTML.query("#debate-step-#{e.position} textarea") |> Enum.count() == 1
    # Nothing to open until the agent has answered.
    assert debate |> LazyHTML.query("#open-early-#{e.position}") |> Enum.count() == 0
  end

  test "shows Gemini's answer, and lets you open the step anyway", %{
    conn: conn,
    profile: p,
    express: e
  } do
    gemini_answers(@disagree)
    conn = argue(conn, p, e, "I want to build an API now")

    assert redirected_to(conn) == ~p"/profiles/#{p}/path?debate=#{e.position}"

    assert Phoenix.Flash.get(conn.assigns.flash, :info) ==
             "The AI thinks Express.js should wait. Read why below."

    debate = debate_on_page(conn, p, e)
    assert debate |> LazyHTML.query("[data-verdict=disagree]") |> Enum.count() == 1
    assert debate |> LazyHTML.query("[data-debate-reason]") |> LazyHTML.text() =~ "build an API"
    assert debate |> LazyHTML.query("[data-debate-reply]") |> LazyHTML.text() =~ "event loop"
    assert debate |> LazyHTML.query("li") |> Enum.count() == 2

    assert debate |> LazyHTML.query("#open-early-#{e.position}") |> LazyHTML.text() =~
             "Open it anyway"

    conn = put(recycle(conn), ~p"/profiles/#{p}/path/steps/#{e.id}", %{"open" => "early"})
    assert redirected_to(conn) == ~p"/profiles/#{p}/path?step=#{e.position}"
    assert Phoenix.Flash.get(conn.assigns.flash, :info) =~ "Express.js is open."

    page = conn |> recycle() |> get(~p"/profiles/#{p}/path") |> html_response(200)
    doc = LazyHTML.from_document(page)
    assert doc |> LazyHTML.query("#done-step-#{e.position}") |> Enum.count() == 1

    assert doc |> LazyHTML.query("#debate-#{e.position}") |> LazyHTML.text() =~
             "opened Express.js early"
  end

  test "when Gemini agrees, the button says to start now", %{conn: conn, profile: p, express: e} do
    gemini_answers(%{@disagree | "verdict" => "agree"})
    conn = argue(conn, p, e, "I use Node at work")

    assert Phoenix.Flash.get(conn.assigns.flash, :info) ==
             "The AI thinks you can start Express.js now."

    assert debate_on_page(conn, p, e)
           |> LazyHTML.query("#open-early-#{e.position}")
           |> LazyHTML.text() =~
             "Start Express.js now"
  end

  test "still answers when Gemini fails, and says so", %{conn: conn, profile: p, express: e} do
    Req.Test.stub(LearningPath.LLM.Gemini, &Req.Test.transport_error(&1, :timeout))
    conn = argue(conn, p, e, "I use Node at work")

    assert Phoenix.Flash.get(conn.assigns.flash, :info) =~
             "could not answer just now, so this one comes from the skill graph"

    debate = debate_on_page(conn, p, e)
    assert debate |> LazyHTML.query("[data-verdict=graph]") |> Enum.count() == 1
    assert debate |> LazyHTML.query("#open-early-#{e.position}") |> Enum.count() == 1
  end

  describe "the buttons beside each other" do
    defp page(conn, profile, query) do
      conn
      |> recycle()
      |> get("/profiles/#{profile.id}/path" <> query)
      |> html_response(200)
      |> LazyHTML.from_document()
    end

    defp shown?(doc, id), do: doc |> LazyHTML.query("##{id}:not([hidden])") |> Enum.count() == 1

    test "the debate is closed until you open it, and its button links to it", %{
      conn: conn,
      profile: p,
      express: e
    } do
      doc = page(conn, p, "")
      refute shown?(doc, "debate-#{e.position}")
      tab = LazyHTML.query(doc, "#debate-tab-#{e.position}")
      assert LazyHTML.attribute(tab, "aria-expanded") == ["false"]
      assert LazyHTML.attribute(tab, "aria-controls") == ["debate-#{e.position}"]
      assert LazyHTML.attribute(tab, "href") == ["/profiles/#{p.id}/path?debate=#{e.position}"]
      assert LazyHTML.text(tab) =~ "Want to do this first?"

      doc = page(conn, p, "?debate=#{e.position}")
      assert shown?(doc, "debate-#{e.position}")

      assert doc
             |> LazyHTML.query("#debate-tab-#{e.position}")
             |> LazyHTML.attribute("aria-expanded") == ["true"]
    end

    test "the debate's button says what the AI thinks, beside the study plan's", %{
      conn: conn,
      profile: p,
      express: e
    } do
      gemini_answers(@disagree)
      argue(conn, p, e, "I want to build an API now")

      {:ok, _} =
        e
        |> Ecto.Changeset.change(
          study_plan: %{
            "summary" => "Learn routes.",
            "focus" => ["Routing"],
            "skip" => [],
            "project" => "A small API.",
            "done_when" => "It serves JSON."
          },
          study_plan_source: "ai"
        )
        |> LearningPath.Repo.update()

      doc = page(conn, p, "?plan=#{e.position}")

      assert doc |> LazyHTML.query("#debate-tab-#{e.position}") |> LazyHTML.text() =~
               "The AI says wait"

      assert doc |> LazyHTML.query("#plan-tab-#{e.position}") |> LazyHTML.text() =~ "Study plan"
      # One panel at a time: the plan is open, so the debate is not.
      assert shown?(doc, "plan-#{e.position}")
      refute shown?(doc, "debate-#{e.position}")
    end
  end

  test "an empty reason is sent back", %{conn: conn, profile: p, express: e} do
    conn = argue(conn, p, e, "  ")
    assert redirected_to(conn) == ~p"/profiles/#{p}/path?debate=#{e.position}"
    assert Phoenix.Flash.get(conn.assigns.flash, :error) =~ "Say why"
  end

  test "a step can't be opened early without arguing first", %{conn: conn, profile: p, express: e} do
    conn = put(conn, ~p"/profiles/#{p}/path/steps/#{e.id}", %{"open" => "early"})
    assert Phoenix.Flash.get(conn.assigns.flash, :error) =~ "Say why"
  end
end
