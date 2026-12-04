defmodule LearningPathWeb.ProfileHTML do
  @moduledoc """
  Pages rendered by `LearningPathWeb.ProfileController`.
  """
  use LearningPathWeb, :html

  import LearningPathWeb.LineComponents

  alias LearningPath.Profiles.Profile
  alias LearningPath.Profiles.SkillLevel
  alias LearningPath.Skills
  alias LearningPath.Skills.GapAnalysis
  alias LearningPathWeb.SkillSearch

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

  @doc """
  Skills you can add to your goals, folded behind an "Add more skills" button,
  as searchable cards with logos. Each card
  is a submit button, so one click adds that skill. Search works like the
  skill picker's (see `assets/js/skill_picker.js`), and Enter in the search box
  adds the best match. Without JavaScript the cards still work as buttons.
  """
  attr :action, :string, required: true
  attr :skills, :list, required: true

  def add_skill_picker(assigns) do
    assigns = assign(assigns, :parent_names, Map.new(Skills.list_skills(), &{&1.id, &1.name}))

    ~H"""
    <details id="add-gap" class="group/add mt-8" data-reopen>
      <summary class="btn btn-outline btn-primary btn-sm list-none [&::-webkit-details-marker]:hidden">
        <.icon name="hero-plus-micro" class="size-4 transition-transform group-open/add:rotate-45" />
        <span class="group-open/add:hidden">Add more skills</span>
        <span class="hidden group-open/add:inline">Close</span>
      </summary>
      <.form
        for={%{}}
        action={@action}
        id="add-gap-form"
        data-keep-scroll
        class="mt-3 rounded-box border border-dashed border-base-300 p-4"
      >
        <div id="add-gap-skill" class="space-y-3" data-skill-picker data-pick-one>
          <p class="text-sm text-base-content/60">
            Click a skill to add it. It joins your goals, with anything it builds on that you are missing.
          </p>

          <label class="input w-full">
            <.icon name="hero-magnifying-glass" class="size-4 opacity-60" />
            <input
              type="search"
              id="add-gap-search"
              placeholder="Search, for example k8s, rust or graphql"
              autocomplete="off"
              aria-label="Search skills to add"
              data-skill-search
            />
          </label>

          <div
            class="max-h-72 overflow-y-auto rounded-box border border-base-300 p-2.5"
            data-skill-scroll
          >
            <div class="grid grid-cols-1 gap-2.5 sm:grid-cols-2">
              <button
                :for={skill <- @skills}
                type="submit"
                name="skill_id"
                value={skill.id}
                id={"add-skill-#{skill.id}"}
                aria-label={"Add #{skill.name}"}
                data-skill-card
                data-terms={Enum.join(SkillSearch.terms(skill.name), "|")}
                data-parent={@parent_names[skill.parent_id]}
                class="group flex cursor-pointer items-center gap-3 rounded-xl border border-base-300 bg-base-100 px-3 py-2.5 text-left transition-colors duration-150 hover:border-primary/50 hover:bg-primary/5 focus-visible:border-primary focus-visible:ring-2 focus-visible:ring-primary/50 focus-visible:outline-none"
              >
                <.skill_icon name={skill.name} />
                <span class="min-w-0 flex-1">
                  <span class="block truncate font-medium">{skill.name}</span>
                  <span :if={skill.parent_id} class="block truncate text-xs text-base-content/60">
                    builds on {@parent_names[skill.parent_id]}
                  </span>
                </span>
                <.icon
                  name="hero-plus-circle"
                  class="size-5 shrink-0 text-primary opacity-0 transition-opacity group-hover:opacity-100 group-focus-visible:opacity-100"
                />
              </button>
            </div>
            <p data-skill-empty hidden class="py-6 text-center text-sm text-base-content/60">
              No skills match your search.
            </p>
          </div>
        </div>
      </.form>
    </details>
    """
  end

  @doc """
  A level and years for every known skill. There is a row for every skill, and
  `assets/js/skill_picker.js` shows only the rows of skills ticked in the
  `source` picker. Without JavaScript, the rows of skills already ticked show.
  """
  attr :source, Phoenix.HTML.FormField, required: true
  attr :skills, :list, required: true
  attr :levels, :map, required: true, doc: "skill id => %SkillLevel{} for skills set so far"

  def skill_levels(assigns) do
    assigns =
      assign(assigns, :selected, assigns.source.value |> List.wrap() |> MapSet.new(&to_string/1))

    ~H"""
    <fieldset id="skill-levels" class="space-y-3" data-skill-levels={@source.id}>
      <div>
        <legend class="text-base font-semibold">How well you know them</legend>
        <p class="text-sm text-base-content/70">
          A level for each skill, and the years you have used it if you like.
        </p>
      </div>
      <p
        data-levels-empty
        hidden={MapSet.size(@selected) > 0}
        class="rounded-box border border-dashed border-base-300 px-4 py-5 text-center text-sm text-base-content/60"
      >
        Pick skills above, then set your level in each here.
      </p>
      <ul
        data-levels-list
        hidden={MapSet.size(@selected) == 0}
        class="divide-y divide-base-300 overflow-hidden rounded-box border border-base-300"
      >
        <li
          :for={skill <- @skills}
          id={"level-row-#{skill.id}"}
          data-level-row={skill.id}
          hidden={!MapSet.member?(@selected, to_string(skill.id))}
          class="flex flex-wrap items-center gap-x-4 gap-y-2 px-3 py-2.5"
        >
          <span class="flex min-w-0 flex-1 basis-40 items-center gap-3">
            <.skill_icon name={skill.name} />
            <span class="truncate font-medium">{skill.name}</span>
          </span>
          <span
            role="radiogroup"
            aria-label={"Your level in #{skill.name}"}
            class="inline-flex rounded-field border border-base-300 p-0.5"
          >
            <label
              :for={level <- SkillLevel.levels()}
              class="relative cursor-pointer rounded-[calc(var(--radius-field)-2px)] px-2.5 py-1 text-sm text-base-content/70 transition-colors hover:text-base-content has-checked:bg-primary has-checked:text-primary-content has-focus-visible:ring-2 has-focus-visible:ring-primary/50"
            >
              <input
                type="radio"
                class="sr-only"
                name={"profile[skill_levels][#{skill.id}][level]"}
                value={level}
                checked={level_of(@levels, skill.id) == level}
              />
              {level_label(level)}
            </label>
          </span>
          <label class="input input-sm w-28">
            <input
              type="number"
              min="0"
              max="50"
              name={"profile[skill_levels][#{skill.id}][years]"}
              value={years_of(@levels, skill.id)}
              aria-label={"Years of #{skill.name}"}
              placeholder="0"
            />
            <span class="text-base-content/60">years</span>
          </label>
        </li>
      </ul>
    </fieldset>
    """
  end

  defp level_of(levels, id) do
    case levels[id] do
      %SkillLevel{level: level} -> level
      nil -> :intermediate
    end
  end

  defp years_of(levels, id) do
    case levels[id] do
      %SkillLevel{years: years} -> years
      nil -> nil
    end
  end

  @doc "A level as shown on the page."
  def level_label(:beginner), do: "Beginner"
  def level_label(:intermediate), do: "Intermediate"
  def level_label(:advanced), do: "Advanced"

  @doc "Three cards to pick the kind of goal: a role, a project or a new stack."
  attr :field, Phoenix.HTML.FormField, required: true

  def goal_kind_picker(assigns) do
    assigns =
      assign(assigns,
        kinds: Enum.map(Profile.goal_kinds(), &{&1, goal_kind_card(&1)}),
        errors: Enum.map(assigns.field.errors, &translate_error/1)
      )

    ~H"""
    <fieldset id={@field.id} class="space-y-3">
      <legend class="text-base font-semibold">What are you aiming for?</legend>
      <div class="grid gap-2.5 sm:grid-cols-3">
        <label
          :for={{kind, {icon, title, example}} <- @kinds}
          class="relative flex cursor-pointer gap-3 rounded-xl border border-base-300 bg-base-100 px-3.5 py-3 transition-colors hover:border-primary/50 has-checked:border-primary has-checked:bg-primary/5 has-focus-visible:ring-2 has-focus-visible:ring-primary/50"
        >
          <input
            type="radio"
            class="sr-only"
            id={"#{@field.id}_#{kind}"}
            name={@field.name}
            value={kind}
            checked={to_string(@field.value) == to_string(kind)}
          />
          <.icon name={icon} class="mt-0.5 size-5 shrink-0 text-primary" />
          <span>
            <span class="block font-semibold">{title}</span>
            <span class="block text-sm text-base-content/60">{example}</span>
          </span>
        </label>
      </div>
      <p :for={msg <- @errors} class="flex items-center gap-2 text-sm text-error">
        <.icon name="hero-exclamation-circle" class="size-5" />
        {msg}
      </p>
    </fieldset>
    """
  end

  @doc "The icon, title and example for a kind of goal."
  def goal_kind_card(:role), do: {"hero-briefcase", "A role", "Like backend developer"}
  def goal_kind_card(:project), do: {"hero-rocket-launch", "A project", "Like an online shop"}

  def goal_kind_card(:stack),
    do: {"hero-arrows-right-left", "A new stack", "Like PHP to JavaScript"}

  @doc "Percent done of a profile's path, or nil when it has no path yet."
  def path_percent(%Profile{path: %LearningPath.Paths.Path{} = path}),
    do: LearningPath.Paths.progress(path).percent

  def path_percent(_profile), do: nil

  @doc "Years as a developer, as a sentence."
  def experience_text(1), do: "1 year as a developer."
  def experience_text(years), do: "#{years} years as a developer."

  @doc "A known skill's level and years, like \"advanced, 6 years\", or nil."
  def level_text(nil), do: nil
  def level_text(%SkillLevel{level: level, years: nil}), do: String.downcase(level_label(level))

  def level_text(%SkillLevel{level: level, years: years}),
    do: "#{String.downcase(level_label(level))}, #{count(years, "year", "years")}"

  @doc "The line under the profile name."
  def summary(known_count, %GapAnalysis{missing: missing}, goal_count) do
    known = count(known_count, "skill you know", "skills you know")
    goals = count(goal_count, "goal", "goals")

    case missing do
      [] -> "#{known}. You already cover your #{goals}."
      _ -> "#{known}. #{count(length(missing), "skill", "skills")} to learn for your #{goals}."
    end
  end
end
