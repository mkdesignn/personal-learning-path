defmodule LearningPath.PathsTest do
  use LearningPath.DataCase, async: true

  alias LearningPath.Paths
  alias LearningPath.Paths.{Estimate, Path}
  alias LearningPath.Profiles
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

  describe "pace and finishing" do
    test "the pace is one of the offered ones, and sets the finish date" do
      {:ok, path} = Paths.create_path(profile([], ["Express.js"]))
      assert path.hours_per_week == 10

      assert {:ok, path} = Paths.set_pace(path, "5")
      assert path.hours_per_week == 5
      assert {:error, _} = Paths.set_pace(path, "7")

      # 80 hours at 5 a week: 16 weeks.
      assert Estimate.finish_date(80, 5, ~D[2026-12-04]) == ~D[2027-03-26]
      assert Estimate.weeks(81, 20) == 5
    end

    test "the schedule counts only the hours left, at the path's pace" do
      # JavaScript (40 h), Node.js (25 h), Express.js (15 h).
      {:ok, path} = Paths.create_path(profile([], ["Express.js"]))
      {:ok, path} = Paths.set_step_done(path, hd(path.steps).id, true)

      assert Paths.schedule(path, ~D[2026-12-04]) ==
               %{hours_left: 40, weeks: 4, finish_on: ~D[2027-01-01]}
    end

    test "days taken counts from building the path to the last tick" do
      {:ok, path} = Paths.create_path(profile([], ["TypeScript"]))
      assert Paths.days_taken(path) == nil

      path =
        Enum.reduce(path.steps, path, fn step, path ->
          {:ok, path} = Paths.set_step_done(path, step.id, true)
          path
        end)

      assert Paths.days_taken(path) == 1
    end
  end

  describe "create_path/1" do
    test "more years as a developer means fewer hours, and editing them updates the path" do
      profile = profile([], ["Express.js"])
      {:ok, path} = Paths.create_path(profile)
      # JavaScript, Node.js, Express.js with 4 years: the baseline.
      assert Enum.map(path.steps, & &1.hours) == [40, 25, 15]

      {:ok, profile} = Profiles.update_profile(profile, %{"experience_years" => 12})
      {:ok, path, nil} = Paths.sync_path(profile)
      assert Enum.map(path.steps, & &1.hours) == [30, 20, 10]
      assert path.total_hours == 60
    end

    test "saves the gaps as steps, each right after the skill it builds on" do
      profile = profile(["MySQL"], ["Express.js", "TypeScript", "PostgreSQL"])

      assert {:ok, %Path{} = path} = Paths.create_path(profile)

      names =
        Enum.map(path.steps, fn step ->
          {:ok, s} = Skills.fetch_skill(step.skill_id)
          s.name
        end)

      assert names == ["JavaScript", "Node.js", "Express.js", "TypeScript", "PostgreSQL"]
      assert Enum.map(path.steps, & &1.depth) == [0, 1, 2, 1, 0]
      assert Enum.map(path.steps, & &1.position) == [1, 2, 3, 4, 5]
      assert Enum.map(path.steps, & &1.goal) == [false, false, true, true, true]
    end

    test "estimates hours from the graph level and what the skill builds on" do
      path = profile(["MySQL"], ["Express.js", "PostgreSQL"]) |> Paths.create_path() |> elem(1)

      hours = Map.new(path.steps, &{&1.skill_id, &1.hours})
      # JavaScript: top level, nothing known to build on.
      assert hours[id("JavaScript")] == 40
      # Express.js: two levels down.
      assert hours[id("Express.js")] == 15
      # PostgreSQL: one level down, similar to MySQL, so half of 25.
      assert hours[id("PostgreSQL")] == 15
      assert path.total_hours == Enum.sum(Map.values(hours))

      postgres = Enum.find(path.steps, &(&1.skill_id == id("PostgreSQL")))
      assert {postgres.builds_on_skill_id, postgres.builds_on_kind} == {id("MySQL"), "sibling"}
    end

    test "returns the saved path instead of making a second one" do
      profile = profile([], ["TypeScript"])

      {:ok, first} = Paths.create_path(profile)
      {:ok, again} = Paths.create_path(profile)

      assert again.id == first.id
      assert Repo.aggregate(Path, :count) == 1
    end

    test "refuses a profile with nothing to learn" do
      assert Paths.create_path(profile(["MySQL"], ["SQL"])) == {:error, :nothing_to_learn}
      assert Repo.aggregate(Path, :count) == 0
    end
  end

  test "get_path_for_profile/1 is nil until a path is made" do
    profile = profile([], ["TypeScript"])
    assert Paths.get_path_for_profile(profile) == nil

    {:ok, path} = Paths.create_path(profile)
    assert Paths.get_path_for_profile(profile).id == path.id
  end

  describe "Estimate" do
    test "levels and hints" do
      assert Estimate.hours(0, nil) == 40
      assert Estimate.hours(0, {:parent, :x}) == 30
      assert Estimate.hours(1, {:sibling, :x}) == 15
      assert Estimate.hours(2, {:sibling, :x}) == 10
      assert Estimate.hours(5, nil) == 15

      # How well you know the skill it builds on changes the saving.
      assert Estimate.hours(1, {:sibling, :x}, :beginner) == 20
      assert Estimate.hours(1, {:sibling, :x}, :advanced) == 10
      assert Estimate.hours(0, {:parent, :x}, :beginner) == 35
    end

    test "years as a developer change the hours" do
      # JavaScript, 40 hours for 2 to 4 years.
      assert Estimate.hours(0, nil, :intermediate, 0) == 50
      assert Estimate.hours(0, nil, :intermediate, 3) == 40
      assert Estimate.hours(0, nil, :intermediate, 6) == 35
      assert Estimate.hours(0, nil, :intermediate, 12) == 30
      # Unknown years change nothing, and the floor of 5 hours stays.
      assert Estimate.hours(0, nil, :intermediate, nil) == 40
      assert Estimate.hours(2, {:sibling, :x}, :advanced, 20) == 5
      assert Estimate.hours(0, {:parent, :x}, :advanced) == 25
    end

    test "weeks round up at 10 hours a week" do
      assert Estimate.weeks(0) == 0
      assert Estimate.weeks(10) == 1
      assert Estimate.weeks(11) == 2
    end
  end

  describe "progress" do
    # JavaScript, Node.js, Express.js, TypeScript (depths 0, 1, 2, 1).
    setup do
      {:ok, path} = profile([], ["Express.js", "TypeScript"]) |> Paths.create_path()

      steps =
        Map.new(path.steps, fn step ->
          {:ok, s} = Skills.fetch_skill(step.skill_id)
          {s.name, step.id}
        end)

      %{path: path, step: steps}
    end

    defp states(path) do
      path
      |> Paths.step_states()
      |> Map.new(fn {id, state} ->
        step = Enum.find(path.steps, &(&1.id == id))
        {:ok, skill} = Skills.fetch_skill(step.skill_id)
        {skill.name, state}
      end)
    end

    test "a new path starts at the first step", %{path: path} do
      assert %{done_steps: 0, percent: 0, next_step: next} = Paths.progress(path)
      assert next.position == 1

      assert states(path) == %{
               "JavaScript" => :next,
               "Node.js" => :locked,
               "Express.js" => :locked,
               "TypeScript" => :locked
             }
    end

    test "finishing a step opens the steps that build on it", %{path: path, step: step} do
      {:ok, path} = Paths.set_step_done(path, step["JavaScript"], true)

      assert states(path) == %{
               "JavaScript" => :done,
               "Node.js" => :next,
               "Express.js" => :locked,
               "TypeScript" => :open
             }

      progress = Paths.progress(path)
      assert progress.done_steps == 1
      assert progress.done_hours == 40
      assert progress.percent == div(40 * 100, progress.total_hours)
    end

    test "a step can't be done before the step it builds on", %{path: path, step: step} do
      assert Paths.set_step_done(path, step["Express.js"], true) == {:error, :locked}
    end

    test "a step can't be undone while a step that builds on it is done", %{
      path: path,
      step: step
    } do
      {:ok, path} = Paths.set_step_done(path, step["JavaScript"], true)
      {:ok, path} = Paths.set_step_done(path, step["Node.js"], true)

      assert Paths.set_step_done(path, step["JavaScript"], false) == {:error, :has_done_followers}

      by_id = Map.new(path.steps, &{&1.id, &1})
      refute Paths.undoable?(path, by_id[step["JavaScript"]])
      assert Paths.undoable?(path, by_id[step["Node.js"]])
      refute Paths.undoable?(path, by_id[step["TypeScript"]])

      {:ok, path} = Paths.set_step_done(path, step["Node.js"], false)
      {:ok, path} = Paths.set_step_done(path, step["JavaScript"], false)
      assert Paths.progress(path).done_steps == 0
    end

    test "every step done means 100 percent and no next step", %{path: path, step: step} do
      path =
        Enum.reduce(["JavaScript", "Node.js", "Express.js", "TypeScript"], path, fn name, path ->
          {:ok, path} = Paths.set_step_done(path, step[name], true)
          path
        end)

      assert %{percent: 100, next_step: nil} = Paths.progress(path)

      assert Paths.get_path_for_profile(%LearningPath.Profiles.Profile{id: path.profile_id})
             |> Paths.progress()
             |> Map.get(:percent) == 100
    end

    test "an unknown step id is not found", %{path: path} do
      assert Paths.set_step_done(path, -1, true) == {:error, :not_found}
    end
  end

  test "a path uses the level of the skill a step builds on" do
    hours_for = fn level ->
      {:ok, profile} =
        Profiles.create_profile(
          profile_attrs(%{
            "known_skill_ids" => [id("MySQL")],
            "skill_levels" => %{"#{id("MySQL")}" => %{"level" => level}},
            "goal_skill_ids" => [id("PostgreSQL")]
          })
        )

      {:ok, path} = Paths.create_path(profile)
      [step] = path.steps
      step.hours
    end

    # PostgreSQL is a sibling of MySQL, one level down: 25 hours before the saving.
    assert hours_for.("beginner") == 20
    assert hours_for.("intermediate") == 15
    assert hours_for.("advanced") == 10
  end

  describe "sync_path/1, when the profile changes" do
    defp names(path), do: Enum.map(path.steps, &elem(Skills.fetch_skill(&1.skill_id), 1).name)

    setup do
      profile = profile([], ["Express.js"])
      {:ok, path} = Paths.create_path(profile)
      js = Enum.find(path.steps, &(&1.skill_id == id("JavaScript")))
      {:ok, path} = Paths.set_step_done(path, js.id, true)
      %{profile: profile, path: path}
    end

    test "a new goal adds steps and keeps what is done", %{profile: profile} do
      {:ok, profile} = Profiles.add_goal_skill(profile, id("TypeScript"))

      assert {:ok, path, change} = Paths.sync_path(profile)
      assert names(path) == ["JavaScript", "Node.js", "Express.js", "TypeScript"]
      assert change["added"] == [id("TypeScript")]
      assert change["removed"] == []
      assert change["kept_done"] == 1
      assert path.changes == [change]
      assert %{done_steps: 1, next_step: %{skill_id: next}} = Paths.progress(path)
      assert next == id("Node.js")
      # TypeScript comes after Node.js, so the next step did not move.
      assert change["next_before"] == id("Node.js")
      assert change["next_after"] == id("Node.js")
    end

    test "a change that moves the next step says so", %{profile: profile} do
      # Node.js is next. Knowing it makes Express.js the next step.
      {:ok, profile, :marked_known} = Profiles.remove_gap(profile, id("Node.js"))

      assert {:ok, _path, change} = Paths.sync_path(profile)
      assert {change["next_before"], change["next_after"]} == {id("Node.js"), id("Express.js")}

      assert LearningPathWeb.PathHTML.change_text(change) =~ "Up next is now Express.js."
    end

    test "the last few changes are kept, newest first", %{profile: profile} do
      goals = ["TypeScript", "PostgreSQL", "Docker", "GraphQL", "Redis", "Kubernetes"]

      path =
        Enum.reduce(goals, profile, fn goal, profile ->
          {:ok, profile} = Profiles.add_goal_skill(profile, id(goal))
          {:ok, _path, _change} = Paths.sync_path(profile)
          profile
        end)
        |> Paths.get_path_for_profile()

      assert length(path.changes) == LearningPath.Paths.Path.changes_kept()
      assert id("Kubernetes") in hd(path.changes)["added"]
    end

    test "a removed goal drops its steps", %{profile: profile} do
      {:ok, profile} = Profiles.add_goal_skill(profile, id("TypeScript"))
      {:ok, _path, _} = Paths.sync_path(profile)
      {:ok, profile, :goal_removed} = Profiles.remove_gap(profile, id("Express.js"))

      assert {:ok, path, change} = Paths.sync_path(profile)
      assert names(path) == ["JavaScript", "TypeScript"]
      assert change["removed"] == [id("Node.js"), id("Express.js")]
      assert Paths.progress(path).done_steps == 1
    end

    test "a study plan stays with its step", %{profile: profile, path: path} do
      node = Enum.find(path.steps, &(&1.skill_id == id("Node.js")))
      plan = %{"summary" => "s", "focus" => ["a", "b"], "project" => "p", "done_when" => "d"}

      node
      |> Ecto.Changeset.change(study_plan: plan, study_plan_source: "gemini")
      |> Repo.update!()

      {:ok, profile} = Profiles.add_goal_skill(profile, id("TypeScript"))
      {:ok, path, _} = Paths.sync_path(profile)

      assert Enum.find(path.steps, &(&1.skill_id == id("Node.js"))).study_plan == plan
    end

    test "no change in skills records no change", %{profile: profile} do
      assert {:ok, path, nil} = Paths.sync_path(profile)
      assert path.changes == []
    end

    test "nothing left to learn removes the path", %{profile: profile} do
      {:ok, profile} =
        Profiles.update_profile(profile, %{
          "known_skill_ids" => [id("Express.js")],
          "goal_skill_ids" => [id("Node.js")]
        })

      assert {:ok, nil, %{"removed" => removed}} = Paths.sync_path(profile)
      assert length(removed) == 3
      assert Paths.get_path_for_profile(profile) == nil
    end

    test "a profile without a path has nothing to sync" do
      assert Paths.sync_path(profile([], ["Express.js"])) == {:ok, nil, nil}
    end
  end
end
