defmodule LearningPath.Paths.Daily do
  @moduledoc """
  The daily pace: one short session each workday, like the 20 minutes before
  standup.

  A step of `hours` takes `sessions/1` sessions. Sessions happen on workdays
  (Monday to Friday), one a day. Missing a day never adds work: the next
  session is simply the next one, and the finish date moves by the workdays
  missed. All of it is plain date maths, so it is easy to test.
  """

  @minutes 20

  @doc "How long one session is, in minutes."
  def minutes, do: @minutes

  @doc "Sessions to learn a step of `hours`."
  @spec sessions(non_neg_integer()) :: non_neg_integer()
  def sessions(hours), do: div(hours * 60 + @minutes - 1, @minutes)

  @doc "Whole hours in `sessions` sessions, rounded down."
  @spec hours(non_neg_integer()) :: non_neg_integer()
  def hours(sessions), do: div(sessions * @minutes, 60)

  @doc "Whether a day is a workday, Monday to Friday."
  @spec workday?(Date.t()) :: boolean()
  def workday?(date), do: Date.day_of_week(date) <= 5

  @doc "The first workday after `date`."
  @spec next_workday(Date.t()) :: Date.t()
  def next_workday(date) do
    next = Date.add(date, 1)
    if workday?(next), do: next, else: next_workday(next)
  end

  @doc """
  The day the last of `sessions_left` sessions happens, one per workday,
  starting today if it is a workday and today's session is not done yet.
  """
  @spec finish_date(non_neg_integer(), Date.t(), boolean()) :: Date.t()
  def finish_date(0, today, _done_today?), do: today

  def finish_date(sessions_left, today, done_today?) do
    first = if workday?(today) and not done_today?, do: today, else: next_workday(today)
    Enum.reduce(2..sessions_left//1, first, fn _, day -> next_workday(day) end)
  end

  @doc "Weeks for `sessions_left` sessions at five a week, rounded up."
  @spec weeks(non_neg_integer()) :: non_neg_integer()
  def weeks(sessions_left), do: div(sessions_left + 4, 5)

  @doc "Workdays strictly between the last session and today: the days missed."
  @spec missed_workdays(Date.t(), Date.t()) :: non_neg_integer()
  def missed_workdays(last, today) do
    if Date.diff(today, last) <= 1,
      do: 0,
      else: Date.range(Date.add(last, 1), Date.add(today, -1)) |> Enum.count(&workday?/1)
  end
end
