defmodule LearningPath.Repo.Migrations.RenameGeminiSourceToAi do
  use Ecto.Migration

  # Plans and debates from the language model were saved with the source
  # "gemini". They are now saved as "ai", whatever the provider.
  def up do
    execute "UPDATE path_steps SET study_plan_source = 'ai' WHERE study_plan_source = 'gemini'"

    execute """
    UPDATE path_steps SET debate = json_set(debate, '$.source', 'ai')
    WHERE json_extract(debate, '$.source') = 'gemini'
    """
  end

  def down do
    execute "UPDATE path_steps SET study_plan_source = 'gemini' WHERE study_plan_source = 'ai'"

    execute """
    UPDATE path_steps SET debate = json_set(debate, '$.source', 'gemini')
    WHERE json_extract(debate, '$.source') = 'ai'
    """
  end
end
