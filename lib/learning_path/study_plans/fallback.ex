defmodule LearningPath.StudyPlans.Fallback do
  @moduledoc """
  A study plan built from the skill graph alone, for when Gemini can't give one.
  It is plainer than Gemini's, but always works and uses the same facts: what
  the skill builds on, what the developer knows, and what comes after it.

  The skip list comes from two things the app knows without AI: the skill the
  step builds on, and other programming languages the developer knows when
  this skill is a language too. The graph has no topics, so the lines are
  general, not a list of exact chapters.
  """

  alias LearningPath.Skills

  @doc "A plan with the same keys as a Gemini plan."
  @spec plan(map()) :: map()
  def plan(facts) do
    %{
      "summary" => summary(facts),
      "skip" => skip(facts),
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
        {"sibling", other} -> "What #{facts.skill} does differently from #{other}"
        _ -> facts.parent && "How #{facts.skill} uses what you learned in #{facts.parent}"
      end,
      "The core ideas you will use every day, one at a time",
      facts.needed_for != [] && "What #{Skills.join_names(facts.needed_for)} will need from it"
    ]
    |> Enum.filter(&is_binary/1)
  end

  defp skip(facts) do
    [
      case facts.builds_on do
        {"sibling", other} ->
          "The ideas #{facts.skill} shares with #{other}: skim them, you know them from #{other}"

        {"parent", other} ->
          "Any intro to #{other}: #{facts.skill} builds on it, and you know it already"

        _ ->
          nil
      end,
      case Map.get(facts, :other_languages, []) do
        [] ->
          nil

        languages ->
          "Variables, loops, functions and other basics: you know them from #{Skills.join_names(Enum.take(languages, 3))}. " <>
            "Skim them and learn how #{facts.skill} writes them"
      end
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
      "You can explain the main ideas of #{skill}, finish your project on your own, and feel ready to start #{Skills.join_names(needed_for)}."
end
