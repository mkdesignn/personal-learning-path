defmodule LearningPath.Repo.Migrations.AddDailySessions do
  use Ecto.Migration

  def change do
    alter table(:paths) do
      # Set for the daily pace (20 minutes each workday), nil for a weekly pace.
      add :minutes_a_day, :integer
      # The last day a daily session was done, to notice missed days.
      add :last_session_on, :date
    end

    alter table(:path_steps) do
      add :sessions_done, :integer, null: false, default: 0
    end
  end
end
