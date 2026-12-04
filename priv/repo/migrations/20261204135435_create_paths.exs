defmodule LearningPath.Repo.Migrations.CreatePaths do
  use Ecto.Migration

  # A path is a saved snapshot of a profile's gaps as ordered steps, so progress
  # can be tracked on a list that doesn't move. Skill ids point into the
  # in-memory graph (D4), so they have no foreign keys.
  def change do
    create table(:paths) do
      add :profile_id, references(:profiles, on_delete: :delete_all), null: false
      add :total_hours, :integer, null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:paths, [:profile_id])

    create table(:path_steps) do
      add :path_id, references(:paths, on_delete: :delete_all), null: false
      add :position, :integer, null: false
      add :skill_id, :integer, null: false
      add :depth, :integer, null: false
      add :goal, :boolean, null: false
      add :hours, :integer, null: false
      add :builds_on_skill_id, :integer
      add :builds_on_kind, :string
    end

    create unique_index(:path_steps, [:path_id, :position])
  end
end
