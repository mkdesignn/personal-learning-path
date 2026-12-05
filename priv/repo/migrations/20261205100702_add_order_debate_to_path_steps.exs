defmodule LearningPath.Repo.Migrations.AddOrderDebateToPathSteps do
  use Ecto.Migration

  def change do
    alter table(:path_steps) do
      # The last time the developer argued about doing this step early, and
      # what the agent said back.
      add :debate, :map
      # Set when the developer opened the step before the step it builds on.
      add :opened_early_at, :utc_datetime
    end
  end
end
