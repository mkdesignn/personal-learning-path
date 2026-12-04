defmodule LearningPath.Skills.GapAnalysis do
  @moduledoc """
  Compares what a developer knows with the skills a goal needs.

  `missing` is ordered so every skill comes after its parent, and goals keep
  the order they were given in. A goal skill the developer already knows goes
  to `covered` instead.
  """

  alias LearningPath.Skills.{Gap, Graph, Skill}

  defstruct missing: [], covered: []

  @type t :: %__MODULE__{missing: [Gap.t()], covered: [Skill.t()]}

  @doc """
  Knowing a skill counts as knowing its parents: someone who knows MySQL knows SQL.
  Known skill ids that are not in the graph are ignored, since a profile may
  hold skills from outside the starter kit. An unknown goal id is an error.
  """
  @spec analyze(Graph.t(), Enumerable.t(Skill.id()), [Skill.id()]) ::
          {:ok, t()} | {:error, {:unknown_skill, Skill.id()}}
  def analyze(%Graph{} = graph, known_ids, goal_ids) do
    ticked = MapSet.new(known_ids)
    known = with_implied_parents(graph, known_ids)

    with {:ok, goals} <- fetch_all(graph, goal_ids) do
      goal_set = MapSet.new(goal_ids)
      {covered, open} = Enum.split_with(goals, &MapSet.member?(known, &1.id))

      {gaps, _seen} =
        Enum.reduce(open, {[], MapSet.new()}, fn goal, {gaps, seen} ->
          graph
          |> learning_chain(goal)
          |> Enum.reject(fn {skill, _next} ->
            MapSet.member?(known, skill.id) or MapSet.member?(seen, skill.id)
          end)
          |> Enum.reduce({gaps, seen}, fn {skill, next}, {gaps, seen} ->
            gap = %Gap{
              skill: skill,
              reason: reason(skill, next, goal_set),
              builds_on: builds_on(graph, skill, ticked, known)
            }

            {[gap | gaps], MapSet.put(seen, skill.id)}
          end)
        end)

      {:ok, %__MODULE__{missing: Enum.reverse(gaps), covered: covered}}
    end
  end

  @type branch :: %{gap: Gap.t(), children: [branch()]}

  @doc """
  The missing skills as a tree: each gap sits under the missing skill it builds on.

  A gap whose parent is known (or has no parent) is a root. Roots and children
  keep the order of `missing`, so a tree read top to bottom is still a valid
  learning order: JavaScript, then Node.js, then Express.js.
  """
  @spec tree(t()) :: [branch()]
  def tree(%__MODULE__{missing: missing}) do
    missing_ids = MapSet.new(missing, & &1.skill.id)

    by_parent =
      Enum.group_by(missing, fn %Gap{skill: skill} ->
        if MapSet.member?(missing_ids, skill.parent_id), do: skill.parent_id, else: :root
      end)

    branches(by_parent, :root)
  end

  defp branches(by_parent, key) do
    for gap <- Map.get(by_parent, key, []) do
      %{gap: gap, children: branches(by_parent, gap.skill.id)}
    end
  end

  defp fetch_all(graph, ids) do
    Enum.reduce_while(ids, {:ok, []}, fn id, {:ok, acc} ->
      case Graph.fetch(graph, id) do
        {:ok, skill} -> {:cont, {:ok, [skill | acc]}}
        :error -> {:halt, {:error, {:unknown_skill, id}}}
      end
    end)
    |> case do
      {:ok, skills} -> {:ok, Enum.reverse(skills)}
      error -> error
    end
  end

  # Root first, ending with the goal. Each skill is paired with the one that builds on it.
  defp learning_chain(graph, goal) do
    chain = Enum.reverse([goal | Graph.ancestors(graph, goal.id)])
    Enum.zip(chain, tl(chain) ++ [nil])
  end

  defp reason(skill, next, goal_set) do
    if MapSet.member?(goal_set, skill.id) or next == nil,
      do: :goal,
      else: {:prerequisite_for, next}
  end

  defp builds_on(_graph, %Skill{parent_id: nil}, _ticked, _known), do: nil

  # A parent the developer ticked is the clearest hint: Node.js builds on
  # JavaScript, even if they also know Vue.js. Without that, a known sibling is
  # more specific than a parent known only through a child: PostgreSQL is
  # similar to MySQL, and SQL was never ticked.
  defp builds_on(graph, %Skill{parent_id: parent_id} = skill, ticked, known) do
    parent = Map.fetch!(graph.skills, parent_id)

    sibling =
      graph
      |> Graph.children(parent_id)
      |> Enum.filter(&(&1.id != skill.id and MapSet.member?(known, &1.id)))
      |> Enum.min_by(& &1.name, fn -> nil end)

    cond do
      MapSet.member?(ticked, parent_id) -> {:parent, parent}
      sibling -> {:sibling, sibling}
      MapSet.member?(known, parent_id) -> {:parent, parent}
      true -> nil
    end
  end

  defp with_implied_parents(graph, known_ids) do
    Enum.reduce(known_ids, MapSet.new(), fn id, known ->
      graph
      |> Graph.ancestors(id)
      |> Enum.reduce(MapSet.put(known, id), &MapSet.put(&2, &1.id))
    end)
  end
end
