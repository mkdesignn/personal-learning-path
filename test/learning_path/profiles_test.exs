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
               Profiles.create_profile(
                 profile_attrs(%{
                   "name" => "  Ada  ",
                   "known_skill_ids" => ["#{@mysql}"],
                   "goal_skill_ids" => ["#{@postgres}", "#{@typescript}"]
                 })
               )

      assert profile.name == "Ada"

      reloaded = Profiles.get_profile!(profile.id)
      assert reloaded.known_skill_ids == [@mysql]
      assert reloaded.goal_skill_ids == [@postgres, @typescript]
    end

    test "allows a profile with no known skills" do
      assert {:ok, profile} =
               Profiles.create_profile(
                 profile_attrs(%{"name" => "Ada", "goal_skill_ids" => [@postgres]})
               )

      assert profile.known_skill_ids == []
    end

    test "drops duplicate ids" do
      assert {:ok, profile} =
               Profiles.create_profile(
                 profile_attrs(%{
                   "name" => "Ada",
                   "goal_skill_ids" => [@postgres, @postgres]
                 })
               )

      assert profile.goal_skill_ids == [@postgres]
    end

    test "needs a name and at least one goal skill" do
      assert {:error, changeset} = Profiles.create_profile(profile_attrs(%{"name" => " "}))

      assert %{name: ["can't be blank"], goal_skill_ids: ["pick at least one goal skill"]} =
               errors_on(changeset)
    end

    test "rejects a goal skill that is also a known skill" do
      assert {:error, changeset} =
               Profiles.create_profile(
                 profile_attrs(%{
                   "name" => "Ada",
                   "known_skill_ids" => [@mysql, @typescript],
                   "goal_skill_ids" => [@postgres, @mysql]
                 })
               )

      assert %{goal_skill_ids: ["you already know MySQL"]} = errors_on(changeset)
    end

    test "rejects skill ids that are not in the graph" do
      assert {:error, changeset} =
               Profiles.create_profile(
                 profile_attrs(%{
                   "name" => "Ada",
                   "known_skill_ids" => [999_999],
                   "goal_skill_ids" => [@postgres]
                 })
               )

      assert %{known_skill_ids: ["has unknown skills: 999999"]} = errors_on(changeset)
    end
  end

  describe "analyze_gaps/1" do
    @sql 92
    @devops 177
    @kubernetes 88

    test "lists missing skills parents first, with why each is needed" do
      {:ok, profile} =
        Profiles.create_profile(
          profile_attrs(%{
            "name" => "Ada",
            "known_skill_ids" => [@mysql],
            "goal_skill_ids" => [@postgres, @kubernetes]
          })
        )

      analysis = Profiles.analyze_gaps(profile)

      assert [postgres, devops, kubernetes] = analysis.missing
      assert {postgres.skill.id, postgres.reason} == {@postgres, :goal}
      assert {:sibling, %{id: @mysql}} = postgres.builds_on
      assert {devops.skill.id, devops.reason} == {@devops, {:prerequisite_for, kubernetes.skill}}
      assert kubernetes.skill.id == @kubernetes
    end

    test "a goal known through a child skill is covered, not missing" do
      {:ok, profile} =
        Profiles.create_profile(
          profile_attrs(%{
            "name" => "Ada",
            "known_skill_ids" => [@mysql],
            "goal_skill_ids" => [@sql]
          })
        )

      assert %{missing: [], covered: [%{id: @sql}]} = Profiles.analyze_gaps(profile)
    end

    test "skips goal ids that are no longer in the graph" do
      profile = %Profile{known_skill_ids: [], goal_skill_ids: [999_999, @postgres]}

      assert %{missing: missing} = Profiles.analyze_gaps(profile)
      assert Enum.map(missing, & &1.skill.id) == [@sql, @postgres]
    end
  end

  describe "levels, experience and goal" do
    test "stores a level and years for each known skill" do
      {:ok, profile} =
        Profiles.create_profile(
          profile_attrs(%{
            "known_skill_ids" => ["#{@mysql}", "#{@typescript}"],
            "skill_levels" => %{
              "#{@mysql}" => %{"level" => "advanced", "years" => "6"},
              "#{@typescript}" => %{"level" => "beginner", "years" => ""},
              # A row for a skill that isn't ticked is dropped.
              "#{@postgres}" => %{"level" => "advanced", "years" => "9"}
            },
            "goal_skill_ids" => ["#{@postgres}"]
          })
        )

      profile = Profiles.get_profile!(profile.id)

      assert [
               %{skill_id: @mysql, level: :advanced, years: 6},
               %{skill_id: @typescript, level: :beginner, years: nil}
             ] = profile.skill_levels

      assert Profile.skill_level(profile, @mysql).level == :advanced
      assert Profile.skill_level(profile, @postgres) == nil
    end

    test "a known skill with no level sent counts as intermediate" do
      {:ok, profile} =
        Profiles.create_profile(
          profile_attrs(%{"known_skill_ids" => [@mysql], "goal_skill_ids" => [@postgres]})
        )

      assert [%{skill_id: @mysql, level: :intermediate, years: nil}] = profile.skill_levels
    end

    test "stores experience and the goal" do
      {:ok, profile} =
        Profiles.create_profile(
          profile_attrs(%{
            "experience_years" => "7",
            "goal_kind" => "project",
            "goal_description" => "  An online shop for my bakery  ",
            "goal_skill_ids" => [@postgres]
          })
        )

      assert %{
               experience_years: 7,
               goal_kind: :project,
               goal_description: "An online shop for my bakery"
             } =
               Profiles.get_profile!(profile.id)
    end

    test "checks the new fields" do
      {:error, changeset} =
        Profiles.create_profile(%{
          "name" => "Ada",
          "goal_skill_ids" => [@postgres],
          "experience_years" => "-1",
          "goal_kind" => "astronaut",
          "goal_description" => String.duplicate("a", 161)
        })

      assert %{
               experience_years: [_],
               goal_kind: ["is invalid"],
               goal_description: ["should be at most 160 character(s)"]
             } = errors_on(changeset)

      {:error, changeset} =
        Profiles.create_profile(%{"name" => "Ada", "goal_skill_ids" => [@postgres]})

      assert %{experience_years: ["can't be blank"], goal_kind: ["can't be blank"]} =
               errors_on(changeset)

      {:error, changeset} =
        Profiles.create_profile(
          profile_attrs(%{
            "known_skill_ids" => [@mysql],
            "skill_levels" => %{"#{@mysql}" => %{"level" => "guru", "years" => "99"}},
            "goal_skill_ids" => [@postgres]
          })
        )

      assert %{skill_levels: [%{level: ["is invalid"], years: [_]}]} = errors_on(changeset)
    end
  end

  describe "adding and removing gaps" do
    defp skill_id(name), do: elem(LearningPath.Skills.find_skill_by_name(name), 1).id

    defp missing(profile),
      do: profile |> Profiles.analyze_gaps() |> Map.fetch!(:missing) |> Enum.map(& &1.skill.name)

    setup do
      {:ok, profile} =
        Profiles.create_profile(profile_attrs(%{"goal_skill_ids" => [skill_id("Express.js")]}))

      %{profile: profile}
    end

    test "adding a skill makes it a goal, with its missing parents", %{profile: profile} do
      {:ok, profile} = Profiles.add_goal_skill(profile, skill_id("Kubernetes"))
      assert missing(profile) == ["JavaScript", "Node.js", "Express.js", "DevOps", "Kubernetes"]
    end

    test "a skill can't be added twice or if you know it", %{profile: profile} do
      assert {:error, _} = Profiles.add_goal_skill(profile, skill_id("Express.js"))

      {:ok, profile} = Profiles.update_profile(profile, %{"known_skill_ids" => [skill_id("PHP")]})
      assert {:error, changeset} = Profiles.add_goal_skill(profile, skill_id("PHP"))
      assert %{goal_skill_ids: ["you already know PHP"]} = errors_on(changeset)
    end

    test "removing a goal drops it", %{profile: profile} do
      {:ok, profile} = Profiles.add_goal_skill(profile, skill_id("Kubernetes"))
      assert {:ok, profile, :goal_removed} = Profiles.remove_gap(profile, skill_id("Kubernetes"))
      assert missing(profile) == ["JavaScript", "Node.js", "Express.js"]
    end

    test "removing a skill needed on the way marks it as known", %{profile: profile} do
      assert {:ok, profile, :marked_known} = Profiles.remove_gap(profile, skill_id("Node.js"))
      assert skill_id("Node.js") in profile.known_skill_ids
      assert Profile.skill_level(profile, skill_id("Node.js")).level == :intermediate
      # Knowing Node.js means knowing the JavaScript it builds on.
      assert missing(profile) == ["Express.js"]
    end

    test "the last goal can't be removed", %{profile: profile} do
      assert Profiles.remove_gap(profile, skill_id("Express.js")) == {:error, :last_goal}
    end

    test "a skill that isn't a gap can't be removed", %{profile: profile} do
      assert Profiles.remove_gap(profile, skill_id("Kubernetes")) == {:error, :not_a_gap}
    end
  end
end
