defmodule LearningPath.StudyPlans do
  @moduledoc """
  The agent feature: a short study plan for one step of a path, written by a
  language model (Gemini, see `LearningPath.LLM`) for this developer, with what
  they already know in mind.

  A plan is a map with string keys, saved on the step:

      %{"summary" => "...", "focus" => ["...", ...], "project" => "...", "done_when" => "..."}

  Gemini can fail in many ways: no key, too slow, an error status, or an answer
  that is not the shape asked for. In every case the developer still gets a plan,
  built from the skill graph by `LearningPath.StudyPlans.Fallback`, and the step
  remembers that it came from the fallback, so Gemini can be asked again later.
  """

  alias LearningPath.LLM
  alias LearningPath.Paths
  alias LearningPath.Paths.{Path, Step}
  alias LearningPath.Profiles.Profile
  alias LearningPath.Repo
  alias LearningPath.Skills
  alias LearningPath.StudyPlans.Fallback

  @max_text 400
  @max_focus_item 160

  @system """
  You are a study coach for software developers. You write short, concrete
  study plans for one skill. Use plain, simple English. Build on what the
  developer already knows and name it where it helps. Do not invent links,
  books or course names. Keep every point short.
  """

  @schema %{
    type: "OBJECT",
    properties: %{
      summary: %{
        type: "STRING",
        description: "One or two sentences: what to learn and why, for this developer."
      },
      focus: %{
        type: "ARRAY",
        items: %{type: "STRING"},
        description: "Three to five topics to study, in order, each a short phrase."
      },
      project: %{type: "STRING", description: "One small project that practices the skill."},
      done_when: %{
        type: "STRING",
        description: "How the developer can tell they are ready for the next step."
      }
    },
    required: ["summary", "focus", "project", "done_when"]
  }

  @typedoc "Why a plan came from the fallback instead of Gemini."
  @type fallback_reason :: LLM.reason() | :invalid_plan

  @doc """
  Writes a study plan for a step and saves it on the step. Returns the updated
  step and either `:gemini` or `{:fallback, reason}`. Never fails because of
  Gemini: only a missing step is an error.
  """
  @spec create_plan(Profile.t(), Path.t(), integer(), keyword()) ::
          {:ok, Step.t(), :gemini | {:fallback, fallback_reason()}} | {:error, :not_found}
  def create_plan(%Profile{} = profile, %Path{steps: steps}, step_id, opts \\ []) do
    with %Step{} = step <- Enum.find(steps, &(&1.id == step_id)) || {:error, :not_found},
         {:ok, facts} <- facts(profile, steps, step) do
      {plan, source} =
        case ask_gemini(facts, opts) do
          {:ok, plan} -> {plan, :gemini}
          {:error, reason} -> {Fallback.plan(facts), {:fallback, reason}}
        end

      step =
        step
        |> Ecto.Changeset.change(
          study_plan: plan,
          study_plan_source: if(source == :gemini, do: "gemini", else: "fallback")
        )
        |> Repo.update!()

      {:ok, step, source}
    else
      _ -> {:error, :not_found}
    end
  end

  @doc """
  The plan a step gets without the language model, built from the skill graph.
  The path page shows it next to the model's plan, so you can see what the
  model adds. It makes no call, so it is cheap to build on every page view.
  """
  @spec graph_plan(Profile.t(), [Step.t()], Step.t()) :: map() | nil
  def graph_plan(%Profile{} = profile, steps, %Step{} = step) do
    case facts(profile, steps, step) do
      {:ok, facts} -> Fallback.plan(facts)
      :error -> nil
    end
  end

  @doc """
  What the prompt and the fallback know about a step: the skill, what it
  builds on, the skills the developer knows (with their level), their
  experience and goal, and the steps waiting on it. Never their name.
  """
  @spec facts(Profile.t(), [Step.t()], Step.t()) :: {:ok, map()} | :error
  def facts(%Profile{} = profile, steps, %Step{} = step) do
    with {:ok, skill} <- Skills.fetch_skill(step.skill_id) do
      parent = skill.parent_id && Skills.name(skill.parent_id)

      {:ok,
       %{
         skill: skill.name,
         parent: parent,
         goal?: step.goal,
         hours: step.hours,
         builds_on:
           step.builds_on_skill_id && {step.builds_on_kind, Skills.name(step.builds_on_skill_id)},
         known: known_with_levels(profile),
         experience_years: profile.experience_years,
         goal: profile.goal_kind && {profile.goal_kind, profile.goal_description},
         needed_for:
           steps
           |> Paths.steps_under(step)
           |> Enum.map(& &1.skill_id)
           |> Skills.fetch_skills()
           |> Enum.map(& &1.name)
       }}
    end
  end

  @doc "The prompt sent to the language model for a step's facts."
  @spec prompt(map()) :: String.t()
  def prompt(facts) do
    known =
      if facts.known == [], do: "nothing yet from our list", else: Enum.join(facts.known, ", ")

    lines = [
      "Write a study plan for #{facts.skill}.",
      "The developer already knows: #{known}.",
      facts[:experience_years] &&
        "They have #{facts.experience_years} years of experience as a developer.",
      case facts[:goal] do
        {:role, text} -> "Their goal is a role: #{text}. Shape the plan toward that role."
        {:project, text} -> "Their goal is a project: #{text}. Shape the project toward it."
        {:stack, text} -> "Their goal is a new stack: #{text}."
        _ -> nil
      end,
      facts.parent && "#{facts.skill} builds on #{facts.parent}, which they learn or know first.",
      case facts.builds_on do
        {"sibling", other} -> "They know #{other}, which is similar. Point out what carries over."
        {"parent", other} -> "They know #{other}, which #{facts.skill} builds on."
        _ -> nil
      end,
      facts.needed_for != [] &&
        "After this they learn #{Enum.join(facts.needed_for, ", ")}, so cover what those need.",
      if(facts.goal?, do: "#{facts.skill} is one of their goals.", else: nil),
      "They have about #{facts.hours} hours for it. Fit the plan and the project into that time."
    ]

    lines |> Enum.filter(&is_binary/1) |> Enum.join("\n")
  end

  @doc """
  Checks an answer is a plan we can show: the four fields, all plain text of a
  sensible length, with two to six focus points. Anything else is rejected.
  """
  @spec validate(term()) :: {:ok, map()} | :error
  def validate(%{
        "summary" => summary,
        "focus" => focus,
        "project" => project,
        "done_when" => done_when
      })
      when is_list(focus) do
    with {:ok, summary} <- text(summary, @max_text),
         {:ok, project} <- text(project, @max_text),
         {:ok, done_when} <- text(done_when, @max_text),
         {:ok, focus} <- focus(focus) do
      {:ok,
       %{"summary" => summary, "focus" => focus, "project" => project, "done_when" => done_when}}
    end
  end

  def validate(_answer), do: :error

  defp ask_gemini(facts, opts) do
    with {:ok, answer} <- LLM.generate_json(@system, prompt(facts), @schema, opts),
         {:ok, plan} <- validate(answer) |> invalid_as_error() do
      {:ok, plan}
    end
  end

  defp invalid_as_error(:error), do: {:error, :invalid_plan}
  defp invalid_as_error(ok), do: ok

  defp focus(items) do
    items = Enum.map(items, &text(&1, @max_focus_item))

    if length(items) in 2..6 and Enum.all?(items, &match?({:ok, _}, &1)),
      do: {:ok, Enum.map(items, &elem(&1, 1))},
      else: :error
  end

  defp text(value, max) when is_binary(value) do
    value = String.trim(value)
    if value != "" and String.length(value) <= max, do: {:ok, value}, else: :error
  end

  defp text(_value, _max), do: :error

  # "PHP (advanced, 6 years)", "MySQL (beginner)".
  defp known_with_levels(profile) do
    for skill <- Skills.fetch_skills(profile.known_skill_ids) do
      case Profile.skill_level(profile, skill.id) do
        %{level: level, years: nil} -> "#{skill.name} (#{level})"
        %{level: level, years: years} -> "#{skill.name} (#{level}, #{years} years)"
        nil -> skill.name
      end
    end
  end
end
