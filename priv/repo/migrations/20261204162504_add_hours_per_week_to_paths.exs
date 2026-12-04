defmodule LearningPath.Repo.Migrations.AddHoursPerWeekToPaths do
  use Ecto.Migration

  def change do
    alter table(:paths) do
      add :hours_per_week, :integer, null: false, default: 10
    end
  end
end
