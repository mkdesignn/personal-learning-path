defmodule LearningPath.Skills.GraphTest do
  use ExUnit.Case, async: true

  alias LearningPath.Skills.{Graph, Skill}

  @entries [
    %{"id" => 7, "name" => "JavaScript", "parent_id" => nil},
    %{"id" => 26, "name" => "TypeScript", "parent_id" => 7},
    %{"id" => 33, "name" => "Node.js", "parent_id" => 7},
    %{"id" => 113, "name" => "Next.js", "parent_id" => 33}
  ]

  describe "load/1 with the starter kit file" do
    test "loads all 100 skills" do
      assert {:ok, graph} =
               Graph.load(Application.app_dir(:learning_path, "priv/data/skills.json"))

      assert length(Graph.skills(graph)) == 100
    end
  end

  describe "from_entries/1" do
    test "builds the graph with parents and children" do
      assert {:ok, graph} = Graph.from_entries(@entries)
      assert {:ok, %Skill{name: "TypeScript", parent_id: 7}} = Graph.fetch(graph, 26)

      assert graph |> Graph.children(7) |> Enum.map(& &1.name) |> Enum.sort() == [
               "Node.js",
               "TypeScript"
             ]
    end

    test "rejects a duplicate id" do
      entries = @entries ++ [%{"id" => 26, "name" => "TS again", "parent_id" => nil}]
      assert Graph.from_entries(entries) == {:error, {:duplicate_id, 26}}
    end

    test "rejects a parent that does not exist" do
      entries = [%{"id" => 26, "name" => "TypeScript", "parent_id" => 999}]
      assert Graph.from_entries(entries) == {:error, {:unknown_parent, 26, 999}}
    end

    test "rejects a cycle" do
      entries = [
        %{"id" => 1, "name" => "A", "parent_id" => 2},
        %{"id" => 2, "name" => "B", "parent_id" => 1}
      ]

      assert {:error, {:cycle, _id}} = Graph.from_entries(entries)
    end

    test "rejects an entry without a name" do
      entry = %{"id" => 5, "parent_id" => nil}
      assert Graph.from_entries([entry]) == {:error, {:invalid_entry, entry}}
    end
  end

  test "from_json/1 rejects JSON that is not a list" do
    assert Graph.from_json(~s({"id": 1})) == {:error, :invalid_json}
    assert Graph.from_json("not json") == {:error, :invalid_json}
  end

  test "ancestors/2 lists parents closest first" do
    {:ok, graph} = Graph.from_entries(@entries)

    assert graph |> Graph.ancestors(113) |> Enum.map(& &1.name) == ["Node.js", "JavaScript"]
    assert Graph.ancestors(graph, 7) == []
  end

  test "find_by_name/2 ignores case and spaces" do
    {:ok, graph} = Graph.from_entries(@entries)

    assert {:ok, %Skill{id: 26}} = Graph.find_by_name(graph, "  typescript ")
    assert Graph.find_by_name(graph, "Elixir") == :error
  end
end
