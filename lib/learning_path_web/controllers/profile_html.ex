defmodule LearningPathWeb.ProfileHTML do
  @moduledoc """
  Pages rendered by `LearningPathWeb.ProfileController`.
  """
  use LearningPathWeb, :html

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
  `kind` sets the marker: a passed stop, "you are here", a goal, or the last goal.
  """
  attr :kind, :atom, required: true, values: [:passed, :here, :goal, :terminus]
  attr :first, :boolean, default: false
  attr :rest, :global
  slot :inner_block, required: true

  def stop(assigns) do
    ~H"""
    <li class="relative grid grid-cols-[2rem_1fr] gap-x-4" {@rest}>
      <span
        aria-hidden="true"
        class={[
          "absolute left-4 w-1 -translate-x-1/2",
          if(@first, do: "top-3", else: "top-0"),
          if(@kind == :terminus, do: "h-3", else: "bottom-0"),
          if(@kind == :passed, do: "bg-base-content/20", else: "bg-primary")
        ]}
      />
      <span class="relative z-10 flex h-6 items-center justify-center" aria-hidden="true">
        <span class={[
          "block rounded-full",
          @kind == :passed && "size-3.5 bg-base-content/40",
          @kind == :here && "size-5 bg-secondary ring-4 ring-secondary/30",
          @kind == :goal && "size-4 border-4 border-primary bg-base-100",
          @kind == :terminus && "size-6 border-[6px] border-primary bg-base-100"
        ]} />
      </span>
      <div class={["min-w-0", @kind != :terminus && "pb-8"]}>
        {render_slot(@inner_block)}
      </div>
    </li>
    """
  end

  @doc false
  def count(1, singular, _plural), do: "1 #{singular}"
  def count(n, _singular, plural), do: "#{n} #{plural}"
end
