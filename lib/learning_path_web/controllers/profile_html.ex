defmodule LearningPathWeb.ProfileHTML do
  @moduledoc """
  Pages rendered by `LearningPathWeb.ProfileController`.
  """
  use LearningPathWeb, :html

  alias LearningPath.Skills.{Gap, GapAnalysis}
  alias LearningPathWeb.{SkillIcons, SkillSearch}

  embed_templates "profile_html/*"

  @doc """
  Searchable skill cards with checkboxes, for a field that holds a list of skill ids.

  The search box and the selected count are filled in by `assets/js/skill_picker.js`.
  Without JavaScript the cards still work as plain checkboxes.
  """
  attr :field, Phoenix.HTML.FormField, required: true
  attr :skills, :list, required: true
  attr :label, :string, required: true
  attr :hint, :string, default: nil

  attr :excludes, :string,
    default: nil,
    doc: "DOM id of another picker; skills ticked there are left out of this one"

  def skill_picker(assigns) do
    selected = assigns.field.value |> List.wrap() |> MapSet.new(&to_string/1)
    names = Map.new(assigns.skills, &{&1.id, &1.name})

    # Not `used_input?/1`: an empty checkbox group sends no param at all, and its
    # error must still show. Changeset forms only carry errors after a submit.
    assigns =
      assign(assigns,
        selected: selected,
        parent_names: names,
        errors: Enum.map(assigns.field.errors, &translate_error/1)
      )

    ~H"""
    <fieldset id={@field.id} class="space-y-3" data-skill-picker data-excludes={@excludes}>
      <div class="flex flex-wrap items-end justify-between gap-2">
        <div>
          <legend class="text-base font-semibold">{@label}</legend>
          <p :if={@hint} class="text-sm text-base-content/70">{@hint}</p>
        </div>
        <span class="badge badge-ghost" data-selected-count>
          {MapSet.size(@selected)} selected
        </span>
      </div>

      <label class="input w-full">
        <.icon name="hero-magnifying-glass" class="size-4 opacity-60" />
        <input
          type="search"
          id={"#{@field.id}_search"}
          placeholder="Search, for example vue3, k8s or postgres"
          autocomplete="off"
          aria-label={"Search #{@label}"}
          data-skill-search
        />
      </label>

      <div
        class="max-h-80 overflow-y-auto rounded-box border border-base-300 p-2.5"
        data-skill-scroll
      >
        <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-2.5">
          <label
            :for={skill <- @skills}
            data-skill-card
            data-terms={Enum.join(SkillSearch.terms(skill.name), "|")}
            data-parent={@parent_names[skill.parent_id]}
            class={
              [
                # `relative` keeps the visually hidden checkbox inside the card. Without
                # it, the 200 hidden inputs sit outside the scroll box and stretch the page.
                "group relative flex items-center gap-3 rounded-xl border border-base-300",
                "bg-base-100 px-3 py-2.5",
                "cursor-pointer transition-colors duration-150 hover:border-primary/50",
                "has-checked:border-primary has-checked:bg-primary/5",
                "has-focus-visible:ring-2 has-focus-visible:ring-primary/50"
              ]
            }
          >
            <input
              type="checkbox"
              id={"#{@field.id}_#{skill.id}"}
              name={@field.name <> "[]"}
              value={skill.id}
              checked={MapSet.member?(@selected, to_string(skill.id))}
              class="sr-only"
            />
            <.skill_icon name={skill.name} />
            <span class="min-w-0 flex-1">
              <span class="block truncate font-medium">{skill.name}</span>
              <span :if={skill.parent_id} class="block truncate text-xs text-base-content/60">
                builds on {@parent_names[skill.parent_id]}
              </span>
            </span>
            <.icon
              name="hero-check-circle-solid"
              class="size-5 shrink-0 text-primary opacity-0 transition group-has-checked:opacity-100"
            />
          </label>
        </div>
        <p data-skill-empty hidden class="py-6 text-center text-sm text-base-content/60">
          No skills match your search.
        </p>
      </div>

      <p :for={msg <- @errors} class="flex gap-2 items-center text-sm text-error">
        <.icon name="hero-exclamation-circle" class="size-5" />
        {msg}
      </p>
    </fieldset>
    """
  end

  @doc "A skill's logo on a light tile, or a hero icon when it has no logo."
  attr :name, :string, required: true
  attr :size, :atom, default: :md, values: [:sm, :md]

  def skill_icon(assigns) do
    assigns = assign(assigns, :icon, SkillIcons.for_name(assigns.name))

    ~H"""
    <span class={[
      "flex shrink-0 items-center justify-center bg-white ring-1 ring-base-300",
      @size == :md && "size-9 rounded-lg",
      @size == :sm && "size-6 rounded-full"
    ]}>
      <%= case @icon do %>
        <% {:logo, file} -> %>
          <img
            src={~p"/images/skills/#{file}"}
            alt=""
            class={if(@size == :md, do: "size-5", else: "size-3.5")}
            loading="lazy"
          />
        <% {:hero, hero} -> %>
          <.icon
            name={hero}
            class={["text-slate-600", if(@size == :md, do: "size-5", else: "size-3.5")]}
          />
      <% end %>
    </span>
    """
  end

  @doc """
  One stop on the profile line: the rail with its marker on the left, content on the right.

  `kind` sets the marker: a passed stop, "you are here", a skill needed first,
  a goal, or the last stop. The rail is grey up to "you are here" (ground already
  covered) and green after it. `first` and `last` end the rail at the marker.
  """
  attr :kind, :atom, required: true, values: [:passed, :here]
  attr :index, :integer, default: 0, doc: "position on the line, for the draw-in delay"
  attr :first, :boolean, default: false
  attr :last, :boolean, default: false
  attr :rest, :global
  slot :inner_block, required: true

  def stop(assigns) do
    ~H"""
    <li class="line-row relative grid grid-cols-[2rem_1fr] gap-x-4" style={"--i: #{@index}"} {@rest}>
      <span
        :if={!@first}
        aria-hidden="true"
        class={[
          "absolute top-0 left-4 h-3 w-1 -translate-x-1/2",
          if(@kind in [:passed, :here], do: "bg-base-content/20", else: "bg-primary")
        ]}
      />
      <span
        :if={!@last}
        aria-hidden="true"
        class={[
          "absolute top-3 bottom-0 left-4 w-1 -translate-x-1/2",
          if(@kind == :passed, do: "bg-base-content/20", else: "bg-primary")
        ]}
      />
      <span class="relative z-10 flex h-6 items-center justify-center" aria-hidden="true">
        <span class={[
          "block rounded-full",
          @kind == :passed && "size-3.5 bg-base-content/40",
          @kind == :here && "size-5 bg-secondary ring-4 ring-secondary/30"
        ]} />
      </span>
      <div class={["min-w-0", !@last && "pb-8"]}>
        {render_slot(@inner_block)}
      </div>
    </li>
    """
  end

  @doc """
  Flattens the gap tree into rows, each with what to draw in the columns to its left.

  Every column is 2rem wide, the width of the main line's column. A row at depth
  `d` has `guides` for columns `0..d-2` (`:line` where an ancestor's branch goes
  on below it), a `connector` in column `d-1` (`:tee` when a sibling or the main
  line follows, `:elbow` when this is the last branch), and its own marker in
  column `d`. `up` joins a root to the main line above it, and `down` carries
  the line on to the row's children or the next root.
  """
  def gap_rows(tree) do
    last = length(tree) - 1

    tree
    |> Enum.with_index()
    |> Enum.flat_map(fn {branch, i} -> rows(branch, 0, [], nil, i < last) end)
  end

  defp rows(%{gap: gap, children: children}, depth, guides, connector, line_goes_on?) do
    row = %{
      gap: gap,
      needed_for: Enum.map(children, & &1.gap.skill.name),
      depth: depth,
      guides: guides,
      connector: connector,
      up: depth == 0,
      down: children != [] or line_goes_on?
    }

    child_guides =
      if depth == 0, do: [], else: guides ++ [if(connector == :tee, do: :line, else: :blank)]

    last = length(children) - 1

    child_rows =
      children
      |> Enum.with_index()
      |> Enum.flat_map(fn {child, i} ->
        child_connector = if i < last or line_goes_on?, do: :tee, else: :elbow
        rows(child, depth + 1, child_guides, child_connector, false)
      end)

    [row | child_rows]
  end

  @doc """
  One missing skill on the line, drawn from the columns `gap_rows/1` worked out.
  `start` marks the first skill to learn with a pulse and a label.
  """
  attr :row, :map, required: true
  attr :index, :integer, required: true
  attr :last, :boolean, default: false
  attr :start, :boolean, default: false

  def gap_row(assigns) do
    ~H"""
    <li
      class="line-row relative flex"
      style={"--i: #{@index}"}
      data-gap={if @row.gap.reason == :goal, do: "goal", else: "prerequisite"}
      data-depth={@row.depth}
    >
      <span :for={guide <- @row.guides} class="relative w-8 shrink-0" aria-hidden="true">
        <span :if={guide == :line} class="absolute inset-y-0 left-4 w-1 -translate-x-1/2 bg-primary" />
      </span>
      <span :if={@row.connector} class="relative w-8 shrink-0" aria-hidden="true">
        <%!-- The rounded corner that turns from the parent's line into this branch. --%>
        <span class="absolute top-0 right-0 left-[calc(1rem-2px)] h-[calc(0.75rem+2px)] rounded-bl-[10px] border-b-4 border-l-4 border-primary" />
        <span
          :if={@row.connector == :tee}
          class="absolute top-3 bottom-0 left-4 w-1 -translate-x-1/2 bg-primary"
        />
      </span>
      <span class="relative w-8 shrink-0" aria-hidden="true">
        <span :if={@row.up} class="absolute top-0 left-4 h-3 w-1 -translate-x-1/2 bg-primary" />
        <span
          :if={@row.connector}
          class="absolute top-3 left-0 h-1 w-4 -translate-y-1/2 bg-primary"
        />
        <span :if={@row.down} class="absolute top-3 bottom-0 left-4 w-1 -translate-x-1/2 bg-primary" />
        <span class="relative z-10 flex h-6 items-center justify-center">
          <span
            :if={@start}
            class="absolute size-5 rounded-full bg-primary/40 motion-safe:animate-ping"
          />
          <span class={[
            "relative block rounded-full border-primary bg-base-100",
            if(@row.gap.reason == :goal,
              do: "size-5 border-[5px]",
              else: "size-3.5 border-[3px]"
            )
          ]} />
        </span>
      </span>
      <div class={["min-w-0 flex-1 pl-4", !@last && "pb-7"]}>
        <div class="-mt-1.5 flex items-center gap-3">
          <.skill_icon name={@row.gap.skill.name} />
          <div class="min-w-0">
            <h2 class="flex items-center gap-2 text-lg font-semibold">
              <span class="truncate">{@row.gap.skill.name}</span>
              <span
                :if={@start}
                id="start-here"
                class="shrink-0 rounded-full bg-secondary px-2 py-0.5 text-xs font-semibold text-secondary-content"
              >
                Start here
              </span>
            </h2>
            <p class="text-sm text-base-content/60">{reason_text(@row)}</p>
          </div>
        </div>
        <p
          :if={hint = builds_on_text(@row.gap)}
          class="mt-2 ml-12 inline-flex items-center gap-2 rounded-full bg-base-200 py-0.5 pr-3 pl-0.5 text-sm"
        >
          <.skill_icon name={elem(@row.gap.builds_on, 1).name} size={:sm} />
          {hint}
        </p>
      </div>
    </li>
    """
  end

  @doc """
  Why a skill is missing, in words, naming every missing skill that builds on
  it: "Needed first for Express.js and Next.js".
  """
  def reason_text(%{gap: %Gap{reason: :goal}, needed_for: []}), do: "Goal"

  def reason_text(%{gap: %Gap{reason: :goal}, needed_for: names}),
    do: "Goal, and needed first for #{join_names(names)}"

  def reason_text(%{gap: %Gap{reason: {:prerequisite_for, next}}, needed_for: []}),
    do: "Needed first for #{next.name}"

  def reason_text(%{needed_for: names}), do: "Needed first for #{join_names(names)}"

  defp join_names([one]), do: one
  defp join_names(names), do: "#{Enum.join(Enum.drop(names, -1), ", ")} and #{List.last(names)}"

  @doc "What a missing skill builds on, in words, or nil."
  def builds_on_text(%Gap{builds_on: {:sibling, skill}}),
    do: "Similar to #{skill.name}, which you know"

  def builds_on_text(%Gap{builds_on: {:parent, skill}}),
    do: "Builds on #{skill.name}, which you know"

  def builds_on_text(%Gap{builds_on: nil}), do: nil

  @doc "The line under the profile name."
  def summary(known_count, %GapAnalysis{missing: missing}, goal_count) do
    known = count(known_count, "skill you know", "skills you know")
    goals = count(goal_count, "goal", "goals")

    case missing do
      [] -> "#{known}. You already cover your #{goals}."
      _ -> "#{known}. #{count(length(missing), "skill", "skills")} to learn for your #{goals}."
    end
  end

  @doc false
  def count(1, singular, _plural), do: "1 #{singular}"
  def count(n, _singular, plural), do: "#{n} #{plural}"
end
