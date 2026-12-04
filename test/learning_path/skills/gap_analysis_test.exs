defmodule LearningPath.Skills.GapAnalysisTest do
  use ExUnit.Case, async: true

  alias LearningPath.Skills
  alias LearningPath.Skills.{Gap, GapAnalysis, Graph, Skill}

  @javascript 7
  @typescript 26
  @node 33
  @react 9
  @sql 92
  @postgres 14
  @mysql 5
  @php 1

  setup do
    {:ok, graph} =
      Graph.from_entries([
        %{"id" => @javascript, "name" => "JavaScript", "parent_id" => nil},
        %{"id" => @typescript, "name" => "TypeScript", "parent_id" => @javascript},
        %{"id" => @node, "name" => "Node.js", "parent_id" => @javascript},
        %{"id" => @react, "name" => "React.js", "parent_id" => @javascript},
        %{"id" => @sql, "name" => "SQL", "parent_id" => nil},
        %{"id" => @postgres, "name" => "PostgreSQL", "parent_id" => @sql},
        %{"id" => @mysql, "name" => "MySQL", "parent_id" => @sql},
        %{"id" => @php, "name" => "PHP", "parent_id" => nil}
      ])

    %{graph: graph}
  end

  defp missing_names(%GapAnalysis{missing: missing}), do: Enum.map(missing, & &1.skill.name)

  defp gap_for(%GapAnalysis{missing: missing}, id), do: Enum.find(missing, &(&1.skill.id == id))

  test "puts a missing parent before the skill that builds on it", %{graph: graph} do
    {:ok, result} = GapAnalysis.analyze(graph, [@php], [@typescript])

    assert missing_names(result) == ["JavaScript", "TypeScript"]

    assert %Gap{reason: {:prerequisite_for, %Skill{id: @typescript}}} =
             gap_for(result, @javascript)

    assert %Gap{reason: :goal} = gap_for(result, @typescript)
  end

  test "lists a shared parent once and keeps the goal order", %{graph: graph} do
    {:ok, result} = GapAnalysis.analyze(graph, [], [@typescript, @node, @react])

    assert missing_names(result) == ["JavaScript", "TypeScript", "Node.js", "React.js"]
  end

  test "marks a parent as a goal when it was asked for directly", %{graph: graph} do
    {:ok, result} = GapAnalysis.analyze(graph, [], [@typescript, @javascript])

    assert missing_names(result) == ["JavaScript", "TypeScript"]
    assert %Gap{reason: :goal} = gap_for(result, @javascript)
  end

  test "moves goals the developer already knows to covered", %{graph: graph} do
    {:ok, result} = GapAnalysis.analyze(graph, [@sql, @php], [@sql, @postgres])

    assert Enum.map(result.covered, & &1.name) == ["SQL"]
    assert missing_names(result) == ["PostgreSQL"]
  end

  test "notes a known parent the new skill builds on", %{graph: graph} do
    {:ok, result} = GapAnalysis.analyze(graph, [@sql], [@postgres])

    assert %Gap{builds_on: {:parent, %Skill{name: "SQL"}}} = gap_for(result, @postgres)
  end

  test "counts the parents of a known skill as known", %{graph: graph} do
    {:ok, result} = GapAnalysis.analyze(graph, [@mysql], [@sql, @postgres])

    assert Enum.map(result.covered, & &1.name) == ["SQL"]
    assert missing_names(result) == ["PostgreSQL"]
  end

  test "prefers a known sibling over the parent as the hint", %{graph: graph} do
    {:ok, result} = GapAnalysis.analyze(graph, [@mysql], [@postgres])

    assert %Gap{builds_on: {:sibling, %Skill{name: "MySQL"}}} = gap_for(result, @postgres)
  end

  test "prefers a parent the developer ticked over a known sibling", %{graph: graph} do
    {:ok, result} = GapAnalysis.analyze(graph, [@javascript, @react], [@node])

    assert %Gap{builds_on: {:parent, %Skill{name: "JavaScript"}}} = gap_for(result, @node)
  end

  describe "tree/1" do
    defp shape(branches) do
      Enum.map(branches, fn %{gap: gap, children: children} ->
        {gap.skill.name, shape(children)}
      end)
    end

    test "puts each gap under the missing skill it builds on", %{graph: graph} do
      {:ok, result} = GapAnalysis.analyze(graph, [], [@typescript, @postgres, @node])

      assert shape(GapAnalysis.tree(result)) == [
               {"JavaScript", [{"TypeScript", []}, {"Node.js", []}]},
               {"SQL", [{"PostgreSQL", []}]}
             ]
    end

    test "a gap whose parent is known is a root", %{graph: graph} do
      {:ok, result} = GapAnalysis.analyze(graph, [@javascript], [@typescript, @node])

      assert shape(GapAnalysis.tree(result)) == [{"TypeScript", []}, {"Node.js", []}]
    end

    test "nothing missing gives an empty tree", %{graph: graph} do
      {:ok, result} = GapAnalysis.analyze(graph, [@sql], [@sql])
      assert GapAnalysis.tree(result) == []
    end
  end

  test "ignores known skills that are not in the graph", %{graph: graph} do
    assert {:ok, %GapAnalysis{}} = GapAnalysis.analyze(graph, [9999], [@php])
  end

  test "returns an error for a goal skill that is not in the graph", %{graph: graph} do
    assert GapAnalysis.analyze(graph, [], [@php, 9999]) == {:error, {:unknown_skill, 9999}}
  end

  test "works on the starter kit graph through the Skills context" do
    {:ok, typescript} = Skills.find_skill_by_name("TypeScript")
    {:ok, php} = Skills.find_skill_by_name("PHP")

    assert {:ok, result} = Skills.analyze_gaps([php.id], [typescript.id])
    assert missing_names(result) == ["JavaScript", "TypeScript"]
  end
end
