defmodule LearningPath.ProfilesTest do
  use LearningPath.DataCase, async: true

  alias LearningPath.Profiles
  alias LearningPath.Profiles.Profile

  # Ids from priv/data/skills.json.
  @mysql 5
  @postgres 14
  @typescript 26

  describe "create_profile/1" do
    test "saves name, known skills and goal skills" do
      assert {:ok, %Profile{} = profile} =
               Profiles.create_profile(%{
                 "name" => "  Ada  ",
                 "known_skill_ids" => ["#{@mysql}"],
                 "goal_skill_ids" => ["#{@postgres}", "#{@typescript}"]
               })

      assert profile.name == "Ada"

      reloaded = Profiles.get_profile!(profile.id)
      assert reloaded.known_skill_ids == [@mysql]
      assert reloaded.goal_skill_ids == [@postgres, @typescript]
    end

    test "allows a profile with no known skills" do
      assert {:ok, profile} =
               Profiles.create_profile(%{"name" => "Ada", "goal_skill_ids" => [@postgres]})

      assert profile.known_skill_ids == []
    end

    test "drops duplicate ids" do
      assert {:ok, profile} =
               Profiles.create_profile(%{
                 "name" => "Ada",
                 "goal_skill_ids" => [@postgres, @postgres]
               })

      assert profile.goal_skill_ids == [@postgres]
    end

    test "needs a name and at least one goal skill" do
      assert {:error, changeset} = Profiles.create_profile(%{"name" => " "})

      assert %{name: ["can't be blank"], goal_skill_ids: ["pick at least one goal skill"]} =
               errors_on(changeset)
    end

    test "rejects a goal skill that is also a known skill" do
      assert {:error, changeset} =
               Profiles.create_profile(%{
                 "name" => "Ada",
                 "known_skill_ids" => [@mysql, @typescript],
                 "goal_skill_ids" => [@postgres, @mysql]
               })

      assert %{goal_skill_ids: ["you already know MySQL"]} = errors_on(changeset)
    end

    test "rejects skill ids that are not in the graph" do
      assert {:error, changeset} =
               Profiles.create_profile(%{
                 "name" => "Ada",
                 "known_skill_ids" => [999_999],
                 "goal_skill_ids" => [@postgres]
               })

      assert %{known_skill_ids: ["has unknown skills: 999999"]} = errors_on(changeset)
    end
  end

  describe "analyze_gaps/1" do
    @sql 92
    @devops 177
    @kubernetes 88

    test "lists missing skills parents first, with why each is needed" do
      {:ok, profile} =
        Profiles.create_profile(%{
          "name" => "Ada",
          "known_skill_ids" => [@mysql],
          "goal_skill_ids" => [@postgres, @kubernetes]
        })

      analysis = Profiles.analyze_gaps(profile)

      assert [postgres, devops, kubernetes] = analysis.missing
      assert {postgres.skill.id, postgres.reason} == {@postgres, :goal}
      assert {:sibling, %{id: @mysql}} = postgres.builds_on
      assert {devops.skill.id, devops.reason} == {@devops, {:prerequisite_for, kubernetes.skill}}
      assert kubernetes.skill.id == @kubernetes
    end

    test "a goal known through a child skill is covered, not missing" do
      {:ok, profile} =
        Profiles.create_profile(%{
          "name" => "Ada",
          "known_skill_ids" => [@mysql],
          "goal_skill_ids" => [@sql]
        })

      assert %{missing: [], covered: [%{id: @sql}]} = Profiles.analyze_gaps(profile)
    end

    test "skips goal ids that are no longer in the graph" do
      profile = %Profile{known_skill_ids: [], goal_skill_ids: [999_999, @postgres]}

      assert %{missing: missing} = Profiles.analyze_gaps(profile)
      assert Enum.map(missing, & &1.skill.id) == [@sql, @postgres]
    end
  end
end
