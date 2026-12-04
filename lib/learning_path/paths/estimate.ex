defmodule LearningPath.Paths.Estimate do
  @moduledoc """
  Rough hours to learn a skill well enough to use it in a real project.

  The skill graph only has names and parents, so the estimate uses two things
  it can see:

  * Level in the graph. A top-level skill like JavaScript is broad: about 40
    hours. One level down, like TypeScript: about 25. Deeper: about 15.
  * What the skill builds on. A known sibling (PostgreSQL after MySQL) halves
    the time. A known parent (TypeScript after JavaScript) takes off a quarter.

  Hours are rounded to the nearest 5, and never go below 5.
  """

  @base_hours %{0 => 40, 1 => 25}
  @deeper_hours 15
  @hours_per_week 10

  @type builds_on :: nil | {:parent | :sibling, term()}

  @spec hours(non_neg_integer(), builds_on()) :: pos_integer()
  def hours(level, builds_on) do
    base = Map.get(@base_hours, level, @deeper_hours)
    max(5, round(base * factor(builds_on) / 5) * 5)
  end

  defp factor({:sibling, _}), do: 0.5
  defp factor({:parent, _}), do: 0.75
  defp factor(nil), do: 1.0

  @doc "The pace the page assumes when it turns hours into weeks."
  def hours_per_week, do: @hours_per_week

  @spec weeks(non_neg_integer()) :: non_neg_integer()
  def weeks(total_hours), do: div(total_hours + @hours_per_week - 1, @hours_per_week)
end
