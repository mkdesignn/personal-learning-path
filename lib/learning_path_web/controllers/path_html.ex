defmodule LearningPathWeb.PathHTML do
  @moduledoc """
  Pages rendered by `LearningPathWeb.PathController`.
  """
  use LearningPathWeb, :html

  import LearningPathWeb.LineComponents

  embed_templates "path_html/*"

  @doc """
  A message after a change to the profile: `lead` (what was done), then what
  it did to the path, if there is one.
  """
  def change_message(lead, nil), do: lead

  def change_message(lead, %{"path_removed" => true}),
    do: "#{lead} You now cover every goal, so your path was removed."

  def change_message(lead, %{} = change), do: "#{lead} Your path changed. #{change_text(change)}"

  @doc ~S"""
  What changed on a path, in words: "Added TypeScript. Removed Node.js and
  Express.js. 1 done step kept. Up next is now TypeScript."
  """
  def change_text(%{"added" => added, "removed" => removed, "kept_done" => kept} = change) do
    [
      added != [] && "Added #{skill_names(added)}.",
      removed != [] && "Removed #{skill_names(removed)}.",
      kept > 0 && "#{count(kept, "done step", "done steps")} kept.",
      next_text(change)
    ]
    |> Enum.filter(&is_binary/1)
    |> Enum.join(" ")
  end

  defp skill_names(ids),
    do:
      ids
      |> LearningPath.Skills.fetch_skills()
      |> Enum.map(& &1.name)
      |> LearningPath.Skills.join_names()

  # Only when the step to work on moved. Changes saved before this was
  # recorded have no "next_after".
  defp next_text(%{"next_before" => before, "next_after" => next})
       when not is_nil(next) and next != before,
       do: "Up next is now #{LearningPath.Skills.name(next)}."

  defp next_text(_change), do: nil

  @doc "The day of a change, like \"4 Dec\"."
  def change_day(%{"at" => at}) do
    case DateTime.from_iso8601(at) do
      {:ok, at, _} -> "#{at.day} #{Calendar.strftime(at, "%b")}"
      _ -> "Earlier"
    end
  end

  @doc "When a path last changed, like \"on 4 Dec\"."
  def change_date(%{"at" => at}) do
    case DateTime.from_iso8601(at) do
      {:ok, at, _} -> "on #{at.day} #{Calendar.strftime(at, "%b")}"
      _ -> "recently"
    end
  end

  def change_date(_change), do: "recently"

  @doc "How a step's progress state is drawn on the line."
  def line_status(:done), do: :done
  def line_status(:next), do: :next
  def line_status(:locked), do: :locked
  def line_status(:open), do: :todo

  @doc "The label next to the step to work on now."
  def badge(:next, 0), do: "Start here"
  def badge(:next, _done_steps), do: "Up next"
  def badge(_status, _done_steps), do: nil

  @doc """
  The button that asks the language model for a step's study plan. The call can take a few
  seconds, so `assets/js/path_progress.js` shows that it is working.
  """
  attr :profile, :map, required: true
  attr :step, :map, required: true
  attr :label, :string, required: true
  attr :class, :string, default: "btn btn-ghost btn-sm text-primary"

  def plan_button(assigns) do
    ~H"""
    <.form
      for={%{}}
      action={~p"/profiles/#{@profile}/path/steps/#{@step.id}/plan"}
      id={"plan-step-#{@step.position}"}
      data-keep-scroll
      data-busy="Writing your plan..."
    >
      <button class={@class}>
        <span class="contents" data-busy-icon><.icon name="hero-sparkles-micro" class="size-4" /></span>
        <span class="loading loading-spinner loading-xs hidden" data-busy-spinner />
        <span data-busy-label>{@label}</span>
      </button>
    </.form>
    """
  end

  @doc "A step's saved study plan, folded away unless `open`."
  attr :profile, :map, required: true
  attr :step, :map, required: true
  attr :open, :boolean, default: false

  def study_plan(assigns) do
    assigns =
      assign(assigns,
        plan: assigns.step.study_plan,
        gemini?: assigns.step.study_plan_source == "gemini"
      )

    ~H"""
    <details
      id={"plan-#{@step.position}"}
      class="group mt-3 scroll-mt-24 rounded-box border border-base-300 bg-base-100 open:shadow-sm"
      data-source={@step.study_plan_source}
      open={@open}
    >
      <summary class="flex cursor-pointer list-none items-center gap-2 px-4 py-2.5 text-sm font-semibold [&::-webkit-details-marker]:hidden">
        <.icon name="hero-book-open-micro" class="size-4 text-primary" /> Study plan
        <span class="font-normal text-base-content/60">
          {if @gemini?, do: "written by #{LearningPath.LLM.name()}", else: "from the skill graph"}
        </span>
        <.icon
          name="hero-chevron-down-micro"
          class="ml-auto size-4 text-base-content/50 transition-transform group-open:rotate-180"
        />
      </summary>
      <div class="space-y-4 border-t border-base-300 px-4 pt-3 pb-4 text-sm">
        <p data-plan-summary>{@plan["summary"]}</p>
        <div>
          <h3 class="font-semibold">Focus on</h3>
          <ol class="mt-1 list-decimal space-y-1 pl-5 marker:text-base-content/50">
            <li :for={item <- @plan["focus"]}>{item}</li>
          </ol>
        </div>
        <div>
          <h3 class="font-semibold">Build this</h3>
          <p class="mt-1">{@plan["project"]}</p>
        </div>
        <div>
          <h3 class="font-semibold">You are ready when</h3>
          <p class="mt-1">{@plan["done_when"]}</p>
        </div>
        <div
          :if={!@gemini?}
          class="flex flex-wrap items-center justify-between gap-2 rounded-lg bg-base-200 px-3 py-2"
        >
          <p class="text-base-content/70">
            {LearningPath.LLM.name()} could not write this one, so it was built from the skill graph.
          </p>
          <.plan_button
            profile={@profile}
            step={@step}
            label={"Ask #{LearningPath.LLM.name()} again"}
            class="btn btn-ghost btn-xs text-primary"
          />
        </div>
      </div>
    </details>
    """
  end
end
