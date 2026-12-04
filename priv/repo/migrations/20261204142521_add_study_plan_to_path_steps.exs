defmodule LearningPath.Repo.Migrations.AddStudyPlanToPathSteps do
  use Ecto.Migration

  # A short study plan for the step, and who wrote it: "gemini", or "fallback"
  # when the plan was built from the skill graph because Gemini failed.
  def change do
    alter table(:path_steps) do
      add :study_plan, :map
      add :study_plan_source, :string
    end
  end
end
