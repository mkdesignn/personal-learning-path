defmodule LearningPath.Paths.DailyTest do
  use ExUnit.Case, async: true

  alias LearningPath.Paths.Daily

  # 4 Dec 2026 is a Friday.
  @fri ~D[2026-12-04]
  @sat ~D[2026-12-05]
  @mon ~D[2026-12-07]

  test "a step's hours become 20 minute sessions" do
    assert Daily.sessions(25) == 75
    assert Daily.sessions(0) == 0
    assert Daily.hours(75) == 25
    assert Daily.hours(4) == 1
  end

  test "sessions happen on workdays only" do
    assert Daily.workday?(@fri)
    refute Daily.workday?(@sat)
    assert Daily.next_workday(@fri) == @mon
    assert Daily.next_workday(@sat) == @mon
  end

  test "the finish date counts one session a workday" do
    assert Daily.finish_date(0, @sat, false) == @sat
    assert Daily.finish_date(1, @fri, false) == @fri
    # Today's session is done, so the next one is on Monday.
    assert Daily.finish_date(1, @fri, true) == @mon
    # Monday to Friday, then Monday again.
    assert Daily.finish_date(6, @mon, false) == ~D[2026-12-14]
    assert Daily.finish_date(2, @sat, false) == ~D[2026-12-08]
    assert Daily.weeks(75) == 15
    assert Daily.weeks(1) == 1
  end

  test "missed days are the workdays between the last session and today" do
    assert Daily.missed_workdays(~D[2026-12-03], @fri) == 0
    assert Daily.missed_workdays(@fri, @fri) == 0
    # A weekend is not missed.
    assert Daily.missed_workdays(@fri, @mon) == 0
    assert Daily.missed_workdays(@mon, ~D[2026-12-10]) == 2
    assert Daily.missed_workdays(@fri, ~D[2026-12-09]) == 2
  end
end
