defmodule LearningPath.Repo.Migrations.CreateProfiles do
  use Ecto.Migration

  # Skill ids point into the in-memory skill graph (D4), so they are stored as
  # JSON arrays of ids, without foreign keys (D7).
  def change do
    create table(:profiles) do
      add :name, :string, null: false
      add :known_skill_ids, {:array, :integer}, null: false, default: []
      add :goal_skill_ids, {:array, :integer}, null: false, default: []

      timestamps(type: :utc_datetime)
    end
  end
end
