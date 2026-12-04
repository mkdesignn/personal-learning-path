defmodule LearningPath.SkillsTest do
  use ExUnit.Case, async: true

  alias LearningPath.Skills

  defp id(name), do: elem(Skills.find_skill_by_name(name), 1).id

  test "fetch_skills/1 keeps the order and leaves out ids not in the graph" do
    assert Skills.fetch_skills([id("Node.js"), 999_999, id("PHP")]) |> Enum.map(& &1.name) ==
             ["Node.js", "PHP"]
  end

  test "name/1 gives the name, or nil for an id not in the graph" do
    assert Skills.name(id("Express.js")) == "Express.js"
    assert Skills.name(999_999) == nil
  end

  test "join_names/1 joins names for a sentence" do
    assert Skills.join_names([]) == ""
    assert Skills.join_names(["Node.js"]) == "Node.js"
    assert Skills.join_names(["Node.js", "Express.js"]) == "Node.js and Express.js"

    assert Skills.join_names(["JavaScript", "Node.js", "Express.js"]) ==
             "JavaScript, Node.js and Express.js"
  end
end
