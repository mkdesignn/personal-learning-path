defmodule LearningPath.Repo.Migrations.AddCompletedAtToPathSteps do
  use Ecto.Migration

  # When a step was marked as done, or nil while it is still to do.
  def change do
    alter table(:path_steps) do
      add :completed_at, :utc_datetime
    end
  end
end
