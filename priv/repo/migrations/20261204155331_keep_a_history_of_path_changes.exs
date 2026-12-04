defmodule LearningPath.Repo.Migrations.KeepAHistoryOfPathChanges do
  use Ecto.Migration

  # `last_change` held one change. `changes` holds the last few, newest first,
  # starting with the change already saved.
  def up do
    alter table(:paths) do
      add :changes, :text
    end

    execute "UPDATE paths SET changes = json_array(json(last_change)) WHERE last_change IS NOT NULL"
    execute "UPDATE paths SET changes = '[]' WHERE changes IS NULL"

    alter table(:paths) do
      remove :last_change
    end
  end

  def down do
    alter table(:paths) do
      add :last_change, :text
    end

    execute "UPDATE paths SET last_change = json_extract(changes, '$[0]') WHERE json_array_length(changes) > 0"

    alter table(:paths) do
      remove :changes
    end
  end
end
