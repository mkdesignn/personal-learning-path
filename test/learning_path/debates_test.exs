defmodule LearningPath.DebatesTest do
  use LearningPath.DataCase, async: true

  # Failed Gemini calls log a warning, and the crash test logs a crash report.
  @moduletag :capture_log

  alias LearningPath.Debates
  alias LearningPath.Paths
  alias LearningPath.Profiles
  alias LearningPath.Skills

  @agree %{
    "verdict" => "agree",
    "reply" => "With Node.js from work, you can start Express and fill gaps as you go.",
    "points" => ["Watch out for async errors in middleware"]
  }

  defp id(name) do
    {:ok, skill} = Skills.find_skill_by_name(name)
    skill.id
  end

  setup do
    {:ok, profile} =
      Profiles.create_profile(
        profile_attrs(%{"known_skill_ids" => [id("PHP")], "goal_skill_ids" => [id("Express.js")]})
      )

    {:ok, path} = Paths.create_path(profile)
    step = fn name -> Enum.find(path.steps, &(&1.skill_id == id(name))) end
    %{profile: profile, path: path, express: step.("Express.js"), js: step.("JavaScript")}
  end

  defp gemini_answers(json) do
    test_pid = self()

    Req.Test.stub(LearningPath.LLM.Gemini, fn conn ->
      {:ok, body, conn} = Plug.Conn.read_body(conn)
      send(test_pid, {:body, body})

      Req.Test.json(conn, %{
        "candidates" => [%{"content" => %{"parts" => [%{"text" => Jason.encode!(json)}]}}]
      })
    end)
  end

  test "saves Gemini's answer with your reason", %{profile: p, path: path, express: express} do
    gemini_answers(@agree)

    assert {:ok, step, :gemini} = Debates.argue(p, path, express.id, "  I use Node at work  ")
    assert step.debate["verdict"] == "agree"
    assert step.debate["reply"] == @agree["reply"]
    assert step.debate["points"] == @agree["points"]
    assert step.debate["reason"] == "I use Node at work"
    assert step.debate["source"] == "gemini"
  end

  test "tells Gemini what the step waits for and why you want it now", %{
    profile: p,
    path: path,
    express: express
  } do
    gemini_answers(@agree)
    {:ok, _, :gemini} = Debates.argue(p, path, express.id, "I use Node at work")

    assert_receive {:body, body}

    prompt =
      get_in(Jason.decode!(body), ["contents", Access.at(0), "parts", Access.at(0), "text"])

    assert prompt =~ "start Express.js now, before Node.js"
    assert prompt =~ ~s(Their reason, in their own words: "I use Node at work")
    assert prompt =~ "They already know: PHP (intermediate)."
    refute prompt =~ "Ada"
  end

  describe "falls back to the skill graph" do
    defp assert_graph_reply(p, path, step, reason, opts \\ []) do
      assert {:ok, step, {:fallback, ^reason}} = Debates.argue(p, path, step.id, "Because", opts)
      assert step.debate["source"] == "fallback"
      assert step.debate["verdict"] == "disagree"
      assert step.debate["reply"] =~ "Express.js builds on Node.js"
      assert Enum.any?(step.debate["points"], &(&1 =~ "mark it as done"))
      assert {:ok, _} = Debates.validate(step.debate)
    end

    test "when there is no API key", %{profile: p, path: path, express: express} do
      assert_graph_reply(p, path, express, :no_api_key, api_key: nil)
    end

    test "when Gemini times out", %{profile: p, path: path, express: express} do
      Req.Test.stub(LearningPath.LLM.Gemini, &Req.Test.transport_error(&1, :timeout))
      assert_graph_reply(p, path, express, :timeout)
    end

    test "when Gemini returns an error", %{profile: p, path: path, express: express} do
      Req.Test.stub(LearningPath.LLM.Gemini, fn conn ->
        conn |> Plug.Conn.put_status(500) |> Req.Test.json(%{"error" => %{}})
      end)

      assert_graph_reply(p, path, express, {:http_status, 500})
    end

    test "when the call crashes", %{profile: p, path: path, express: express} do
      Req.Test.stub(LearningPath.LLM.Gemini, fn _conn -> raise "boom" end)
      assert_graph_reply(p, path, express, :crashed)
    end

    test "when the answer has the wrong shape", %{profile: p, path: path, express: express} do
      gemini_answers(%{@agree | "verdict" => "maybe"})
      assert_graph_reply(p, path, express, :invalid_answer)

      gemini_answers(%{@agree | "points" => []})
      assert_graph_reply(p, path, express, :invalid_answer)

      gemini_answers(%{@agree | "reply" => String.duplicate("a", 2_000)})
      assert_graph_reply(p, path, express, :invalid_answer)
    end
  end

  test "needs a reason", %{profile: p, path: path, express: express} do
    assert Debates.argue(p, path, express.id, "   ") == {:error, :no_reason}
    assert Debates.argue(p, path, express.id, nil) == {:error, :no_reason}

    assert Debates.argue(p, path, express.id, String.duplicate("a", 501)) ==
             {:error, :no_reason}
  end

  test "only a locked step can be argued about", %{profile: p, path: path, js: js} do
    assert Debates.argue(p, path, js.id, "Why not") == {:error, :not_locked}
    assert Debates.argue(p, path, -1, "Why not") == {:error, :not_found}
  end

  describe "opening a step early" do
    test "needs the agent to have answered", %{profile: p, path: path, express: express} do
      assert Paths.open_early(path, express.id) == {:error, :not_argued}

      {:ok, _, _} = Debates.argue(p, path, express.id, "I use Node at work", api_key: nil)
      path = Paths.get_path_for_profile!(p)
      assert {:ok, path} = Paths.open_early(path, express.id)

      states = Paths.step_states(path)
      assert states[express.id] == :open
      # It can be marked done now, before the steps it builds on.
      assert {:ok, path} = Paths.set_step_done(path, express.id, true)
      assert Paths.step_states(path)[express.id] == :done
    end

    test "only works on a locked step", %{path: path, js: js} do
      assert Paths.open_early(path, js.id) == {:error, :not_locked}
      assert Paths.open_early(path, -1) == {:error, :not_found}
    end

    test "is kept when the path is rebuilt", %{profile: p, path: path, express: express} do
      {:ok, _, _} = Debates.argue(p, path, express.id, "I use Node at work", api_key: nil)
      {:ok, _} = Paths.open_early(Paths.get_path_for_profile!(p), express.id)

      {:ok, profile} = Profiles.update_profile(p, %{"experience_years" => 9})
      {:ok, path, _} = Paths.sync_path(profile)

      express = Enum.find(path.steps, &(&1.skill_id == express.skill_id))
      assert express.opened_early_at
      assert express.debate["reason"] == "I use Node at work"
    end
  end
end
