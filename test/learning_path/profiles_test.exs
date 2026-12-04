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
end
