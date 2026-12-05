defmodule LearningPath.DailySessionsTest do
  use LearningPath.DataCase, async: true

  alias LearningPath.Paths
  alias LearningPath.Paths.Daily
  alias LearningPath.Paths.Step
  alias LearningPath.Profiles
  alias LearningPath.Repo
  alias LearningPath.Skills

  # 7 Dec 2026 is a Monday.
  @mon ~D[2026-12-07]

  setup do
    ids = Enum.map(["Express.js"], &elem(Skills.find_skill_by_name(&1), 1).id)
    {:ok, profile} = Profiles.create_profile(profile_attrs(%{"goal_skill_ids" => ids}))
    # JavaScript (40 h, 120 sessions), Node.js (25 h), Express.js (15 h).
    {:ok, path} = Paths.create_path(profile)
    {:ok, path} = Paths.set_pace(path, "daily")
    %{path: path, js: hd(path.steps)}
  end

  test "the daily pace is 20 minutes, and a weekly pace turns it off", %{path: path} do
    assert path.minutes_a_day == 20
    assert {:ok, path} = Paths.set_pace(path, "10")
    assert path.minutes_a_day == nil
    assert path.hours_per_week == 10
    assert Paths.today(path, @mon) == nil
  end

  test "today's session is the next one on the next step", %{path: path, js: js} do
    today = Paths.today(path, @mon)
    assert today.step.id == js.id
    assert {today.session, today.sessions} == {1, 120}
    assert today.topic == nil
    refute today.done_today?
    assert today.missed == 0

    # 80 hours is 240 sessions: 48 weeks of workdays, from today.
    assert %{weeks: 48, finish_on: finish} = Paths.schedule(path, @mon)
    assert finish == Daily.finish_date(240, @mon, false)
  end

  test "a session is counted, and the time shows in the progress", %{path: path, js: js} do
    assert {:ok, path, :session_done} = Paths.log_session(path, @mon)
    assert {:ok, path, :session_done} = Paths.log_session(path, @mon)
    assert {:ok, path, :session_done} = Paths.log_session(path, @mon)

    assert Enum.find(path.steps, &(&1.id == js.id)).sessions_done == 3
    assert path.last_session_on == @mon
    # Three sessions are one hour.
    assert Paths.progress(path).done_hours == 1

    today = Paths.today(path, @mon)
    assert today.done_today?
    assert today.session == 4
  end

  test "the last session marks the step done", %{path: path, js: js} do
    js |> Ecto.Changeset.change(sessions_done: 119) |> Repo.update!()
    path = Paths.get_path_for_profile!(Repo.preload(path, :profile).profile)

    assert {:ok, path, :step_done} = Paths.log_session(path, @mon)
    assert %Step{completed_at: %DateTime{}} = Enum.find(path.steps, &(&1.id == js.id))
    assert Paths.today(path, @mon).step.id != js.id
  end

  test "the session's topic comes from the study plan", %{path: path, js: js} do
    plan = %{"focus" => ["Syntax", "Functions", "Async", "The DOM"]}
    js |> Ecto.Changeset.change(study_plan: plan, sessions_done: 60) |> Repo.update!()
    path = Paths.get_path_for_profile!(Repo.preload(path, :profile).profile)

    # Session 61 of 120 is in the third quarter.
    assert Paths.today(path, @mon).topic == "Async"
  end

  test "a missed day adds no work, it only moves the finish date", %{path: path} do
    {:ok, path, :session_done} = Paths.log_session(path, @mon)
    before = Paths.schedule(path, @mon).finish_on

    # Back on Thursday: Tuesday and Wednesday were missed.
    thursday = ~D[2026-12-10]
    today = Paths.today(path, thursday)
    assert today.missed == 2
    assert today.session == 2
    assert today.finish_was == before

    # The finish date moves by exactly the two workdays missed.
    after_gap = Paths.schedule(path, thursday).finish_on
    assert after_gap == Enum.reduce(1..2, before, fn _, day -> Daily.next_workday(day) end)
  end
end
