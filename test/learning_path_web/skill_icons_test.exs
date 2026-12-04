defmodule LearningPathWeb.SkillIconsTest do
  use ExUnit.Case, async: true

  alias LearningPath.Skills
  alias LearningPathWeb.SkillIcons

  test "every skill in the graph has its own icon, and every logo file exists" do
    for skill <- Skills.list_skills() do
      case SkillIcons.for_name(skill.name) do
        {:logo, file} ->
          path = Application.app_dir(:learning_path, "priv/static/images/skills/#{file}")
          assert File.exists?(path), "missing logo #{file} for #{skill.name}"

        {:hero, icon} ->
          assert icon != "hero-academic-cap", "#{skill.name} has no icon of its own"
      end
    end
  end

  test "an unknown skill gets the generic icon" do
    assert SkillIcons.for_name("Not a skill") == {:hero, "hero-academic-cap"}
  end
end
