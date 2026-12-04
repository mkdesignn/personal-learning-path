defmodule LearningPath.Repo.Migrations.AddLevelsExperienceAndGoalToProfiles do
  use Ecto.Migration

  # skill_levels holds one entry per known skill (level and years), stored as
  # JSON. The goal is a kind (role, project or stack) and a short description.
  def change do
    alter table(:profiles) do
      add :skill_levels, :map
      add :experience_years, :integer
      add :goal_kind, :string
      add :goal_description, :string
    end
  end
end
