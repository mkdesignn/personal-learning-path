defmodule LearningPath.Paths.Estimate do
  @moduledoc """
  Rough hours to learn a skill well enough to use it in a real project.

  The skill graph only has names and parents, so the estimate uses two things
  it can see:

  * Level in the graph. A top-level skill like JavaScript is broad: about 40
    hours. One level down, like TypeScript: about 25. Deeper: about 15.
  * What the skill builds on, and how well you know it. A known sibling
    (PostgreSQL after MySQL) halves the time, a known parent (TypeScript after
    JavaScript) takes off a quarter. That is for an intermediate level: as a
    beginner you save less, when advanced you save more.

  | Builds on | beginner | intermediate | advanced |
  |-----------|----------|--------------|----------|
  | sibling   | x 0.75   | x 0.5        | x 0.4    |
  | parent    | x 0.9    | x 0.75       | x 0.6    |

  Hours are rounded to the nearest 5, and never go below 5.
  """

  @base_hours %{0 => 40, 1 => 25}
  @deeper_hours 15
  @hours_per_week 10

  @type builds_on :: nil | {:parent | :sibling, term()}

  @factors %{
    sibling: %{beginner: 0.75, intermediate: 0.5, advanced: 0.4},
    parent: %{beginner: 0.9, intermediate: 0.75, advanced: 0.6}
  }

  @doc """
  Hours for a skill at `depth` in the graph. `known_level` is how well the
  developer knows the skill it builds on; skills only implied by another skill
  count as intermediate.
  """
  @spec hours(non_neg_integer(), builds_on(), atom()) :: pos_integer()
  def hours(depth, builds_on, known_level \\ :intermediate) do
    base = Map.get(@base_hours, depth, @deeper_hours)
    max(5, round(base * factor(builds_on, known_level) / 5) * 5)
  end

  defp factor({kind, _skill}, level), do: @factors |> Map.fetch!(kind) |> Map.fetch!(level)
  defp factor(nil, _level), do: 1.0

  @doc "The pace the page assumes when it turns hours into weeks."
  def hours_per_week, do: @hours_per_week

  @spec weeks(non_neg_integer()) :: non_neg_integer()
  def weeks(total_hours), do: div(total_hours + @hours_per_week - 1, @hours_per_week)
end
