defmodule LearningPathWeb.SkillSearchTest do
  use ExUnit.Case, async: true

  alias LearningPath.Skills
  alias LearningPathWeb.SkillSearch

  test "every alias belongs to a skill in the graph" do
    names = MapSet.new(Skills.list_skills(), & &1.name)

    for name <- SkillSearch.aliased_names() do
      assert MapSet.member?(names, name), "alias for unknown skill #{inspect(name)}"
    end
  end

  test "terms start with the skill's own name" do
    assert ["Kubernetes" | aliases] = SkillSearch.terms("Kubernetes")
    assert "k8s" in aliases
    assert SkillSearch.terms("Vite") == ["Vite"]
  end
end
