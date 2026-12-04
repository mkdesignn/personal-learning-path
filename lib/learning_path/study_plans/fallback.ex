defmodule LearningPath.StudyPlans.Fallback do
  @moduledoc """
  A study plan built from the skill graph alone, for when Gemini can't give one.
  It is plainer than Gemini's, but always works and uses the same facts: what
  the skill builds on, what the developer knows, and what comes after it.
  """

  @doc "A plan with the same keys as a Gemini plan."
  @spec plan(map()) :: map()
  def plan(facts) do
    %{
      "summary" => summary(facts),
      "focus" => focus(facts),
      "project" => project(facts),
      "done_when" => done_when(facts)
    }
  end

  defp summary(%{skill: skill, builds_on: {"sibling", other}, hours: hours}),
    do:
      "#{skill} is close to #{other}, which you know, so start from what carries over. Plan about #{hours} hours."

  defp summary(%{skill: skill, builds_on: {"parent", other}, hours: hours}),
    do: "#{skill} builds on #{other}, which you know. Plan about #{hours} hours."

  defp summary(%{skill: skill, parent: parent, hours: hours}) when is_binary(parent),
    do: "#{skill} builds on #{parent}, the step before it. Plan about #{hours} hours."

  defp summary(%{skill: skill, hours: hours}),
    do: "#{skill} is a starting point on your path. Plan about #{hours} hours."

  defp focus(facts) do
    [
      "What #{facts.skill} is for, and the problems it solves",
      "Set up #{facts.skill} and get a first small example running",
      case facts.builds_on do
        {"sibling", other} -> "What works the same as in #{other}, and what is different"
        _ -> facts.parent && "How #{facts.skill} uses what you learned in #{facts.parent}"
      end,
      "The core ideas you will use every day, one at a time",
      facts.needed_for != [] && "What #{join(facts.needed_for)} will need from it"
    ]
    |> Enum.filter(&is_binary/1)
  end

  defp project(%{skill: skill, needed_for: [next | _]}),
    do: "Build a small project with #{skill} that you can grow later when you learn #{next}."

  defp project(%{skill: skill}),
    do:
      "Build a small project with #{skill} from scratch, without following a tutorial step by step."

  defp done_when(%{skill: skill, needed_for: []}),
    do: "You can explain the main ideas of #{skill} and finish your project on your own."

  defp done_when(%{skill: skill, needed_for: needed_for}),
    do:
      "You can explain the main ideas of #{skill}, finish your project on your own, and feel ready to start #{join(needed_for)}."

  defp join([one]), do: one
  defp join(names), do: "#{Enum.join(Enum.drop(names, -1), ", ")} and #{List.last(names)}"
end
