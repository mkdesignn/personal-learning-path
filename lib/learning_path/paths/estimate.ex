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

  * Years as a developer. Experience makes any new skill faster to pick up,
    even one unrelated to what you know. 2 to 4 years is the baseline.

  | Years as a developer | 0 to 1 | 2 to 4 | 5 to 9 | 10 or more |
  |----------------------|--------|--------|--------|------------|
  | Hours                | x 1.2  | x 1.0  | x 0.9  | x 0.8      |

  Hours are rounded to the nearest 5, and never go below 5.
  """

  @base_hours %{0 => 40, 1 => 25}
  @deeper_hours 15
  @hours_per_week 10
  @paces [5, 10, 20]

  @type builds_on :: nil | {:parent | :sibling, term()}

  @factors %{
    sibling: %{beginner: 0.75, intermediate: 0.5, advanced: 0.4},
    parent: %{beginner: 0.9, intermediate: 0.75, advanced: 0.6}
  }

  @doc """
  Hours for a skill at `depth` in the graph. `known_level` is how well the
  developer knows the skill it builds on; skills only implied by another skill
  count as intermediate. `experience_years` is their years as a developer.
  """
  @spec hours(non_neg_integer(), builds_on(), atom(), non_neg_integer() | nil) :: pos_integer()
  def hours(depth, builds_on, known_level \\ :intermediate, experience_years \\ nil) do
    base = Map.get(@base_hours, depth, @deeper_hours)
    hours = base * factor(builds_on, known_level) * experience_factor(experience_years)
    max(5, round(hours / 5) * 5)
  end

  @doc "How years as a developer change the hours. Unknown years change nothing."
  @spec experience_factor(non_neg_integer() | nil) :: float()
  def experience_factor(nil), do: 1.0
  def experience_factor(years) when years <= 1, do: 1.2
  def experience_factor(years) when years <= 4, do: 1.0
  def experience_factor(years) when years <= 9, do: 0.9
  def experience_factor(_years), do: 0.8

  defp factor({kind, _skill}, level), do: @factors |> Map.fetch!(kind) |> Map.fetch!(level)
  defp factor(nil, _level), do: 1.0

  @doc "The pace a new path starts with, in hours a week."
  def hours_per_week, do: @hours_per_week

  @doc "The paces you can pick, in hours a week."
  def paces, do: @paces

  @doc "Weeks to learn `hours` at `per_week` hours a week, rounded up."
  @spec weeks(non_neg_integer(), pos_integer()) :: non_neg_integer()
  def weeks(hours, per_week \\ @hours_per_week), do: div(hours + per_week - 1, per_week)

  @doc "The day you finish `hours` at `per_week` hours a week, starting `today`."
  @spec finish_date(non_neg_integer(), pos_integer(), Date.t()) :: Date.t()
  def finish_date(hours, per_week, %Date{} = today),
    do: Date.add(today, weeks(hours, per_week) * 7)
end
