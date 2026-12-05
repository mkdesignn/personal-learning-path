defmodule LearningPathWeb.PathHTML do
  @moduledoc """
  Pages rendered by `LearningPathWeb.PathController`.
  """
  use LearningPathWeb, :html

  import LearningPathWeb.LineComponents

  alias LearningPath.Paths
  alias LearningPath.Paths.{Daily, Estimate}
  alias LearningPath.Skills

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
      |> Skills.fetch_skills()
      |> Enum.map(& &1.name)
      |> Skills.join_names()

  # Only when the step to work on moved. Changes saved before this was
  # recorded have no "next_after".
  defp next_text(%{"next_before" => before, "next_after" => next})
       when not is_nil(next) and next != before,
       do: "Up next is now #{Skills.name(next)}."

  defp next_text(_change), do: nil

  @doc "The day of a change, like \"4 Dec\", or \"Earlier\" for a change with no day."
  def change_day(change), do: changed_on(change) || "Earlier"

  @doc "When a path last changed, like \"on 4 Dec\"."
  def change_date(change) do
    case changed_on(change) do
      nil -> "recently"
      day -> "on #{day}"
    end
  end

  defp changed_on(%{"at" => at}) when is_binary(at) do
    case DateTime.from_iso8601(at) do
      {:ok, at, _offset} -> Calendar.strftime(at, "%-d %b")
      _ -> nil
    end
  end

  defp changed_on(_change), do: nil

  @doc "How years as a developer changed the hours, for the note under the path."
  def experience_note(nil),
    do: "Add your years as a developer to the profile to fit the hours to you."

  def experience_note(years) do
    lead = "With #{count(years, "year", "years")} as a developer,"

    case Estimate.experience_factor(years) do
      1.0 ->
        "#{lead} the hours are as above."

      factor when factor < 1 ->
        "#{lead} every step takes #{percent(1 - factor)} less."

      factor ->
        "#{lead} every step takes #{percent(factor - 1)} more, to leave room for the basics."
    end
  end

  defp percent(share), do: "#{round(share * 100)}%"

  @doc "A day as shown on the page, like \"12 Mar\", with the year when it is not this one."
  def day_text(%Date{} = date) do
    if date.year == Date.utc_today().year,
      do: Calendar.strftime(date, "%-d %b"),
      else: Calendar.strftime(date, "%-d %b %Y")
  end

  @doc """
  A path's steps as nodes for the line (see `LearningPathWeb.LineComponents`),
  each with its progress state. Steps whose skill left the graph are skipped,
  so an old path still opens.
  """
  def step_nodes(path) do
    states = Paths.step_states(path)

    for step <- path.steps, {:ok, skill} <- [Skills.fetch_skill(step.skill_id)] do
      %{
        step: step,
        status: states[step.id],
        undoable?: Paths.undoable?(path, step),
        skill: skill,
        goal?: step.goal,
        depth: step.depth,
        hours: step.hours,
        builds_on: builds_on(step)
      }
    end
  end

  defp builds_on(%{builds_on_skill_id: nil}), do: nil

  defp builds_on(%{builds_on_skill_id: id, builds_on_kind: kind}) do
    case Skills.fetch_skill(id) do
      {:ok, skill} -> {builds_on_kind(kind), skill}
      :error -> nil
    end
  end

  defp builds_on_kind("parent"), do: :parent
  defp builds_on_kind("sibling"), do: :sibling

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
      <button class={[@class, "aria-busy:cursor-wait"]}>
        <span class="contents" data-busy-icon><.icon name="hero-sparkles-micro" class="size-4" /></span>
        <span class="loading loading-spinner loading-xs hidden" data-busy-spinner />
        <span data-busy-label>{@label}</span>
      </button>
    </.form>
    """
  end

  @doc """
  The buttons that open a step's study plan and its debate, side by side.
  Each is a link that opens its panel below (see `study_plan/1` and
  `debate/1`), so it works without JavaScript; with it,
  `assets/js/step_panels.js` opens the panel in place and closes the other.
  """
  attr :profile, :map, required: true
  attr :step, :map, required: true
  attr :kind, :atom, values: [:plan, :debate], required: true
  attr :open, :boolean, default: false

  def panel_tab(assigns) do
    assigns =
      assign(assigns,
        param: assigns.kind,
        panel: "#{assigns.kind}-#{assigns.step.position}",
        verdict: assigns.step.debate && verdict(assigns.step.debate)
      )

    ~H"""
    <a
      href={~p"/profiles/#{@profile}/path?#{[{@param, @step.position}]}"}
      id={"#{@kind}-tab-#{@step.position}"}
      role="button"
      aria-controls={@panel}
      aria-expanded={to_string(@open)}
      data-panel-tab
      class={[
        "group btn btn-sm btn-ghost gap-1.5 border border-base-300 font-medium",
        "aria-expanded:border-primary/40 aria-expanded:bg-primary/10"
      ]}
    >
      <%= case {@kind, @verdict} do %>
        <% {:plan, _} -> %>
          <.icon name="hero-book-open-micro" class="size-4 text-primary" /> Study plan
        <% {:debate, nil} -> %>
          <.icon name="hero-chat-bubble-left-right-micro" class="size-4 text-primary" />
          Want to do this first?
        <% {:debate, "agree"} -> %>
          <.icon name="hero-hand-thumb-up-micro" class="size-4 text-success" /> The AI agrees
        <% {:debate, "disagree"} -> %>
          <.icon name="hero-hand-raised-micro" class="size-4 text-warning" /> The AI says wait
        <% {:debate, "graph"} -> %>
          <.icon name="hero-share-micro" class="size-4 text-base-content/60" /> The graph says wait
      <% end %>
      <.icon
        name="hero-chevron-down-micro"
        class="size-4 text-base-content/50 transition-transform group-aria-expanded:rotate-180"
      />
    </a>
    """
  end

  @doc """
  A step's saved study plan, hidden unless `open`. It shows the language
  model's plan when the model answered, and the plan from the skill graph when
  it didn't, with a button to ask the model again.
  """
  attr :profile, :map, required: true
  attr :step, :map, required: true
  attr :open, :boolean, default: false

  def study_plan(assigns) do
    assigns =
      assign(assigns,
        plan: assigns.step.study_plan,
        ai?: assigns.step.study_plan_source == "ai"
      )

    ~H"""
    <section
      id={"plan-#{@step.position}"}
      class="mt-3 scroll-mt-24 space-y-4 rounded-box border border-base-300 bg-base-100 px-4 pt-3 pb-4 text-sm shadow-sm"
      data-source={@step.study_plan_source}
      data-panel
      hidden={!@open}
    >
      <p class="text-xs font-semibold text-base-content/60">
        {if @ai?, do: "Study plan written by AI", else: "Study plan from the skill graph"}
      </p>
      <.plan_body plan={@plan} />
      <div
        :if={!@ai?}
        class="flex flex-wrap items-center justify-between gap-2 rounded-lg bg-base-200 px-3 py-2"
      >
        <p class="text-base-content/70">
          The AI could not write this one, so it was built from the skill graph.
        </p>
        <.plan_button
          profile={@profile}
          step={@step}
          label="Ask the AI again"
          class="btn btn-ghost btn-xs text-primary"
        />
      </div>
    </section>
    """
  end

  @doc """
  Today's session at the daily pace: the step and the topic to work on, a
  button to count it, and a word about missed days. Missing a day adds no
  work, so the note only says how far the finish date moved.
  """
  attr :profile, :map, required: true
  attr :today, :map, required: true
  attr :finish_on, Date, required: true

  def today(assigns) do
    assigns =
      assign(assigns,
        skill: Skills.name(assigns.today.step.skill_id),
        minutes: Daily.minutes(),
        next_day: next_day_text(Date.utc_today())
      )

    ~H"""
    <section
      id="today"
      class="mt-5 rounded-box border border-primary/40 bg-primary/5 px-5 py-4"
      data-done-today={to_string(@today.done_today?)}
    >
      <p :if={@today.missed > 0} id="missed-days" class="mb-3 text-sm text-base-content/80">
        <span class="font-semibold">Welcome back.</span>
        You missed {count(@today.missed, "workday", "workdays")}. There is nothing to catch up on: just do the next session.
        Your finish date moved from {day_text(@today.finish_was)} to {day_text(@finish_on)}.
      </p>
      <div class="flex flex-wrap items-start justify-between gap-4">
        <div>
          <h2 class="flex items-center gap-2 text-lg font-bold">
            <.icon name="hero-clock" class="size-5 text-primary" />
            {if @today.done_today?,
              do: "Today's #{@minutes} minutes are done",
              else: "Today's #{@minutes} minutes"}
          </h2>
          <p class="mt-1 text-base-content/80">
            <%= if @today.done_today? do %>
              Next session {@next_day}: {@skill}, session {@today.session} of {@today.sessions}.
            <% else %>
              <span class="font-semibold">{@skill}</span>, session {@today.session} of {@today.sessions}.
            <% end %>
          </p>
          <p :if={@today.topic} id="today-topic" class="mt-1 text-sm text-base-content/70">
            Focus: {@today.topic}
          </p>
          <p :if={!@today.topic} class="mt-1 text-sm text-base-content/70">
            Get a study plan for {@skill} to see what each session covers.
          </p>
        </div>
        <.form
          for={%{}}
          action={~p"/profiles/#{@profile}/path/session"}
          id="log-session"
          data-keep-scroll
        >
          <button class={[
            "btn btn-sm",
            if(@today.done_today?, do: "btn-ghost text-primary", else: "btn-primary")
          ]}>
            <.icon name="hero-check-micro" class="size-4" />
            {if @today.done_today?, do: "Do one more", else: "Done for today"}
          </button>
        </.form>
      </div>
    </section>
    """
  end

  defp next_day_text(today) do
    next = Daily.next_workday(today)
    if Date.diff(next, today) == 1, do: "tomorrow", else: "on #{day_text(next)}"
  end

  @doc "Whether a step on the line has a debate: it is locked, or was argued about and is not done."
  def debate?(row), do: row.status == :locked or (row.step.debate != nil and row.status != :done)

  @doc "The name of the step a step waits for, or nil at the top of the line."
  def waits_for(path, step) do
    case Paths.builds_on_step(path.steps, step) do
      nil -> nil
      waits_for -> Skills.name(waits_for.skill_id)
    end
  end

  @doc """
  Arguing about the order, on a locked step or one opened early, hidden unless
  `open`: the agent's last answer with a button to open the step, and a form
  to say why you want to start it first (folded behind "Argue again" once
  there is an answer).
  """
  attr :profile, :map, required: true
  attr :step, :map, required: true
  attr :locked, :boolean, required: true
  attr :waits_for, :string, required: true
  attr :open, :boolean, default: false

  def debate(assigns) do
    assigns =
      assign(assigns,
        debate: assigns.step.debate,
        skill: Skills.name(assigns.step.skill_id)
      )

    ~H"""
    <section
      id={"debate-#{@step.position}"}
      class="mt-3 scroll-mt-24 rounded-box border border-base-300 bg-base-100 text-sm shadow-sm"
      data-debate
      data-panel
      hidden={!@open}
    >
      <%= if @debate do %>
        <div data-verdict={verdict(@debate)}>
          <div class="border-b border-base-300 px-4 py-2.5">
            <p class="text-xs font-semibold text-base-content/60">You</p>
            <p class="mt-0.5 italic text-base-content/80" data-debate-reason>"{@debate["reason"]}"</p>
          </div>
          <div class="space-y-2 px-4 py-3">
            <p class="flex items-center gap-1.5 font-semibold">
              <%= case verdict(@debate) do %>
                <% "agree" -> %>
                  <.icon name="hero-hand-thumb-up-micro" class="size-4 text-success" /> The AI agrees
                <% "disagree" -> %>
                  <.icon name="hero-hand-raised-micro" class="size-4 text-warning" /> The AI says wait
                <% "graph" -> %>
                  <.icon name="hero-share-micro" class="size-4 text-base-content/60" />
                  From the skill graph
              <% end %>
            </p>
            <p data-debate-reply>{@debate["reply"]}</p>
            <ul class="space-y-1 text-base-content/80">
              <li :for={point <- @debate["points"]} class="flex gap-2">
                <.icon
                  name="hero-chevron-right-micro"
                  class="mt-0.5 size-4 shrink-0 text-base-content/50"
                />
                <span>{point}</span>
              </li>
            </ul>
            <p :if={!@locked and @step.opened_early_at} class="text-xs text-base-content/60">
              You opened {@skill} early, before {@waits_for}.
            </p>
          </div>
        </div>
        <div
          :if={@locked}
          class="flex flex-wrap items-start gap-2 border-t border-base-300 px-4 py-2.5"
        >
          <.form
            for={%{}}
            action={~p"/profiles/#{@profile}/path/steps/#{@step.id}"}
            method="put"
            data-keep-scroll
            id={"open-early-#{@step.position}"}
          >
            <input type="hidden" name="open" value="early" />
            <button class={[
              "btn btn-sm",
              if(verdict(@debate) == "agree", do: "btn-primary", else: "btn-ghost")
            ]}>
              <.icon name="hero-lock-open-micro" class="size-4" />
              {if verdict(@debate) == "agree", do: "Start #{@skill} now", else: "Open it anyway"}
            </button>
          </.form>
          <details id={"debate-form-#{@step.position}"} class="group/argue grow">
            <summary class="btn btn-sm btn-ghost list-none text-primary [&::-webkit-details-marker]:hidden">
              <.icon name="hero-chat-bubble-left-right-micro" class="size-4" /> Argue again
            </summary>
            <.debate_form profile={@profile} step={@step} skill={@skill} waits_for={@waits_for} />
          </details>
        </div>
      <% else %>
        <div :if={@locked} class="px-4 py-3">
          <.debate_form profile={@profile} step={@step} skill={@skill} waits_for={@waits_for} />
        </div>
      <% end %>
    </section>
    """
  end

  attr :profile, :map, required: true
  attr :step, :map, required: true
  attr :skill, :string, required: true
  attr :waits_for, :string, required: true

  defp debate_form(assigns) do
    ~H"""
    <.form
      for={%{}}
      action={~p"/profiles/#{@profile}/path/steps/#{@step.id}/debate"}
      id={"debate-step-#{@step.position}"}
      data-keep-scroll
      data-busy="The AI is thinking..."
      class="mt-2 space-y-2"
    >
      <label for={"reason-#{@step.position}"} class="block">
        Why start {@skill} before {@waits_for}? The AI will tell you what it thinks.
      </label>
      <textarea
        id={"reason-#{@step.position}"}
        name="reason"
        rows="2"
        maxlength="500"
        required
        placeholder={"I already use some #{@waits_for} at work, and..."}
        class="textarea w-full text-sm"
      ></textarea>
      <button class="btn btn-sm btn-outline btn-primary aria-busy:cursor-wait">
        <span class="contents" data-busy-icon><.icon
          name="hero-chat-bubble-left-right-micro"
          class="size-4"
        /></span>
        <span class="loading loading-spinner loading-xs hidden" data-busy-spinner />
        <span data-busy-label>Make your case</span>
      </button>
    </.form>
    """
  end

  defp verdict(%{"source" => "fallback"}), do: "graph"
  defp verdict(%{"verdict" => verdict}), do: verdict

  attr :plan, :map, required: true

  defp plan_body(assigns) do
    ~H"""
    <p data-plan-summary>{@plan["summary"]}</p>
    <div
      :if={@plan["skip"] not in [nil, []]}
      data-plan-skip
      class="rounded-lg border border-success/30 bg-success/5 px-3 py-2.5"
    >
      <h3 class="flex items-center gap-1.5 font-semibold">
        <.icon name="hero-forward-micro" class="size-4 text-success" /> You can skip
      </h3>
      <ul class="mt-1 space-y-1 text-base-content/80">
        <li :for={item <- @plan["skip"]} class="flex gap-2">
          <.icon name="hero-check-micro" class="mt-0.5 size-4 shrink-0 text-success" />
          <span>{item}</span>
        </li>
      </ul>
    </div>
    <div>
      <h3 class="font-semibold">Focus on</h3>
      <ol data-plan-focus class="mt-1 list-decimal space-y-1 pl-5 marker:text-base-content/50">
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
    """
  end
end
