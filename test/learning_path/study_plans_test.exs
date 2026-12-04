defmodule LearningPath.StudyPlansTest do
  use LearningPath.DataCase, async: true

  # Failed Gemini calls log a warning, and the crash test logs a crash report.
  @moduletag :capture_log

  alias LearningPath.Paths
  alias LearningPath.Profiles
  alias LearningPath.Skills
  alias LearningPath.StudyPlans

  @good %{
    "summary" => "Learn Node.js on top of the JavaScript you know.",
    "focus" => ["The event loop", "Modules and npm", "Reading and writing files"],
    "project" => "A small command line tool that renames files.",
    "done_when" => "You can build a small HTTP server without help."
  }

  defp id(name) do
    {:ok, skill} = Skills.find_skill_by_name(name)
    skill.id
  end

  setup do
    {:ok, profile} =
      Profiles.create_profile(
        profile_attrs(%{
          "name" => "Ada",
          "known_skill_ids" => [id("PHP")],
          "goal_skill_ids" => [id("Express.js")]
        })
      )

    {:ok, path} = Paths.create_path(profile)
    node = Enum.find(path.steps, &(&1.skill_id == id("Node.js")))
    %{profile: profile, path: path, node: node}
  end

  defp gemini_answers(json) do
    Req.Test.stub(LearningPath.LLM.Gemini, fn conn ->
      Req.Test.json(conn, %{
        "candidates" => [%{"content" => %{"parts" => [%{"text" => Jason.encode!(json)}]}}]
      })
    end)
  end

  test "saves Gemini's plan when the answer is good", %{profile: profile, path: path, node: node} do
    gemini_answers(@good)

    assert {:ok, step, :gemini} = StudyPlans.create_plan(profile, path, node.id)
    assert step.study_plan == @good
    assert step.study_plan_source == "gemini"
  end

  test "sends what the developer knows and what comes next", %{profile: p, path: path, node: node} do
    test_pid = self()

    Req.Test.stub(LearningPath.LLM.Gemini, fn conn ->
      {:ok, body, conn} = Plug.Conn.read_body(conn)

      send(
        test_pid,
        {:request, conn.request_path, Plug.Conn.get_req_header(conn, "x-goog-api-key"), body}
      )

      Req.Test.json(conn, %{
        "candidates" => [%{"content" => %{"parts" => [%{"text" => Jason.encode!(@good)}]}}]
      })
    end)

    {:ok, _step, :gemini} = StudyPlans.create_plan(p, path, node.id)

    assert_receive {:request, path_called, ["test-key"], body}
    assert path_called == "/v1beta/models/test-model:generateContent"

    prompt =
      get_in(Jason.decode!(body), ["contents", Access.at(0), "parts", Access.at(0), "text"])

    assert prompt =~ "Write a study plan for Node.js."
    assert prompt =~ "already knows: PHP (intermediate)"
    assert prompt =~ "4 years of experience"
    assert prompt =~ "Their goal is a new stack: Move to the JavaScript stack."
    assert prompt =~ "builds on JavaScript"
    assert prompt =~ "After this they learn Express.js"
    refute prompt =~ "Ada"
  end

  describe "falls back to a plan from the skill graph" do
    defp assert_fallback(profile, path, node, reason, opts \\ []) do
      assert {:ok, step, {:fallback, ^reason}} =
               StudyPlans.create_plan(profile, path, node.id, opts)

      assert step.study_plan_source == "fallback"
      assert step.study_plan["summary"] =~ "Node.js builds on JavaScript"
      assert length(step.study_plan["focus"]) >= 3
      assert step.study_plan["project"] =~ "Express.js"
      # The page still has a valid plan to show.
      assert {:ok, _} = StudyPlans.validate(step.study_plan)
    end

    test "when there is no API key", %{profile: profile, path: path, node: node} do
      assert_fallback(profile, path, node, :no_api_key, api_key: nil)
    end

    test "when the connection times out", %{profile: profile, path: path, node: node} do
      Req.Test.stub(LearningPath.LLM.Gemini, &Req.Test.transport_error(&1, :timeout))
      assert_fallback(profile, path, node, :timeout)
    end

    test "when Gemini answers too slowly", %{profile: profile, path: path, node: node} do
      Req.Test.stub(LearningPath.LLM.Gemini, fn conn ->
        # Longer than the 200 ms test timeout: the call is cut off.
        receive do
        after
          1_000 -> Req.Test.json(conn, %{})
        end
      end)

      {time, _} = :timer.tc(fn -> assert_fallback(profile, path, node, :timeout) end)
      assert time < 900_000
    end

    test "when the network is down", %{profile: profile, path: path, node: node} do
      Req.Test.stub(LearningPath.LLM.Gemini, &Req.Test.transport_error(&1, :econnrefused))
      assert_fallback(profile, path, node, :unreachable)
    end

    for status <- [400, 429, 500, 503] do
      test "when Gemini returns #{status}", %{profile: profile, path: path, node: node} do
        Req.Test.stub(LearningPath.LLM.Gemini, fn conn ->
          conn |> Plug.Conn.put_status(unquote(status)) |> Req.Test.json(%{"error" => %{}})
        end)

        assert_fallback(profile, path, node, {:http_status, unquote(status)})
      end
    end

    test "when the answer is not JSON", %{profile: profile, path: path, node: node} do
      Req.Test.stub(LearningPath.LLM.Gemini, fn conn ->
        Req.Test.json(conn, %{
          "candidates" => [%{"content" => %{"parts" => [%{"text" => "Sure! Here is"}]}}]
        })
      end)

      assert_fallback(profile, path, node, :bad_response)
    end

    test "when there are no candidates", %{profile: profile, path: path, node: node} do
      Req.Test.stub(
        LearningPath.LLM.Gemini,
        &Req.Test.json(&1, %{"promptFeedback" => %{"blockReason" => "OTHER"}})
      )

      assert_fallback(profile, path, node, :bad_response)
    end

    test "when the plan has the wrong shape", %{profile: profile, path: path, node: node} do
      gemini_answers(%{@good | "focus" => "one long string"})
      assert_fallback(profile, path, node, :invalid_plan)
    end

    test "when a field is empty or far too long", %{profile: profile, path: path, node: node} do
      gemini_answers(%{@good | "project" => "  "})
      assert_fallback(profile, path, node, :invalid_plan)

      gemini_answers(%{@good | "summary" => String.duplicate("a", 2_000)})
      assert_fallback(profile, path, node, :invalid_plan)
    end

    test "when the call crashes", %{profile: profile, path: path, node: node} do
      Req.Test.stub(LearningPath.LLM.Gemini, fn _conn -> raise "boom" end)
      assert_fallback(profile, path, node, :crashed)
    end
  end

  test "a busy answer is retried, and the retry's plan is used", %{
    profile: p,
    path: path,
    node: node
  } do
    calls = start_supervised!({Agent, fn -> 0 end})

    Req.Test.stub(LearningPath.LLM.Gemini, fn conn ->
      case Agent.get_and_update(calls, &{&1, &1 + 1}) do
        0 ->
          conn |> Plug.Conn.put_status(503) |> Req.Test.json(%{"error" => %{}})

        _ ->
          Req.Test.json(conn, %{
            "candidates" => [%{"content" => %{"parts" => [%{"text" => Jason.encode!(@good)}]}}]
          })
      end
    end)

    assert {:ok, _step, :gemini} = StudyPlans.create_plan(p, path, node.id)
    assert Agent.get(calls, & &1) == 2
  end

  test "asking again after a fallback can give Gemini's plan", %{
    profile: p,
    path: path,
    node: node
  } do
    {:ok, _, {:fallback, :no_api_key}} = StudyPlans.create_plan(p, path, node.id, api_key: nil)
    gemini_answers(@good)
    assert {:ok, step, :gemini} = StudyPlans.create_plan(p, path, node.id)
    assert step.study_plan == @good
  end

  test "an unknown step is not found", %{profile: profile, path: path} do
    assert StudyPlans.create_plan(profile, path, -1) == {:error, :not_found}
  end
end
