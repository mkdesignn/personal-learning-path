defmodule LearningPath.PathsTest do
  use LearningPath.DataCase, async: true

  alias LearningPath.Paths
  alias LearningPath.Paths.{Estimate, Path}
  alias LearningPath.Profiles
  alias LearningPath.Skills

  defp id(name) do
    {:ok, skill} = Skills.find_skill_by_name(name)
    skill.id
  end

  defp profile(known, goals) do
    {:ok, profile} =
      Profiles.create_profile(%{
        "name" => "Ada",
        "known_skill_ids" => Enum.map(known, &id/1),
        "goal_skill_ids" => Enum.map(goals, &id/1)
      })

    profile
  end

  describe "create_path/1" do
    test "saves the gaps as steps, each right after the skill it builds on" do
      profile = profile(["MySQL"], ["Express.js", "TypeScript", "PostgreSQL"])

      assert {:ok, %Path{} = path} = Paths.create_path(profile)

      names =
        Enum.map(path.steps, fn step ->
          {:ok, s} = Skills.fetch_skill(step.skill_id)
          s.name
        end)

      assert names == ["JavaScript", "Node.js", "Express.js", "TypeScript", "PostgreSQL"]
      assert Enum.map(path.steps, & &1.depth) == [0, 1, 2, 1, 0]
      assert Enum.map(path.steps, & &1.position) == [1, 2, 3, 4, 5]
      assert Enum.map(path.steps, & &1.goal) == [false, false, true, true, true]
    end

    test "estimates hours from the graph level and what the skill builds on" do
      path = profile(["MySQL"], ["Express.js", "PostgreSQL"]) |> Paths.create_path() |> elem(1)

      hours = Map.new(path.steps, &{&1.skill_id, &1.hours})
      # JavaScript: top level, nothing known to build on.
      assert hours[id("JavaScript")] == 40
      # Express.js: two levels down.
      assert hours[id("Express.js")] == 15
      # PostgreSQL: one level down, similar to MySQL, so half of 25.
      assert hours[id("PostgreSQL")] == 15
      assert path.total_hours == Enum.sum(Map.values(hours))

      postgres = Enum.find(path.steps, &(&1.skill_id == id("PostgreSQL")))
      assert {postgres.builds_on_skill_id, postgres.builds_on_kind} == {id("MySQL"), "sibling"}
    end

    test "returns the saved path instead of making a second one" do
      profile = profile([], ["TypeScript"])

      {:ok, first} = Paths.create_path(profile)
      {:ok, again} = Paths.create_path(profile)

      assert again.id == first.id
      assert Repo.aggregate(Path, :count) == 1
    end

    test "refuses a profile with nothing to learn" do
      assert Paths.create_path(profile(["MySQL"], ["SQL"])) == {:error, :nothing_to_learn}
      assert Repo.aggregate(Path, :count) == 0
    end
  end

  test "get_path_for_profile/1 is nil until a path is made" do
    profile = profile([], ["TypeScript"])
    assert Paths.get_path_for_profile(profile) == nil

    {:ok, path} = Paths.create_path(profile)
    assert Paths.get_path_for_profile(profile).id == path.id
  end

  describe "Estimate" do
    test "levels and hints" do
      assert Estimate.hours(0, nil) == 40
      assert Estimate.hours(0, {:parent, :x}) == 30
      assert Estimate.hours(1, {:sibling, :x}) == 15
      assert Estimate.hours(2, {:sibling, :x}) == 10
      assert Estimate.hours(5, nil) == 15
    end

    test "weeks round up at 10 hours a week" do
      assert Estimate.weeks(0) == 0
      assert Estimate.weeks(10) == 1
      assert Estimate.weeks(11) == 2
    end
  end
end
