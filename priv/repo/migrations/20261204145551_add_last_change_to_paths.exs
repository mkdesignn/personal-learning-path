defmodule LearningPath.Repo.Migrations.AddLastChangeToPaths do
  use Ecto.Migration

  # What changed the last time the profile changed and the path was rebuilt:
  # the skills added and removed, and how many done steps were kept.
  def change do
    alter table(:paths) do
      add :last_change, :map
    end
  end
end
