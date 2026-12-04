defmodule LearningPathWeb.LineComponents do
  @moduledoc """
  The transit line used on the profile and path pages.

  Skills on the line are plain nodes:

      %{skill: %Skill{}, goal?: boolean, builds_on: nil | {:parent | :sibling, %Skill{}},
        hours: nil | pos_integer, children: [node]}

  Gaps from `LearningPath.Skills.GapAnalysis.tree/1` and saved path steps are
  both turned into nodes, so both pages draw the same line.
  """
  use LearningPathWeb, :html

  alias LearningPathWeb.SkillIcons

  @doc "Nodes from a gap tree."
  def nodes_from_gap_tree(tree) do
    for %{gap: gap, children: children} <- tree do
      %{
        skill: gap.skill,
        goal?: gap.reason == :goal,
        builds_on: gap.builds_on,
        hours: nil,
        children: nodes_from_gap_tree(children)
      }
    end
  end

  @doc """
  Nests a flat list of nodes that each carry a `depth`: every node takes the
  nodes after it with a greater depth as its children.
  """
  def nest_by_depth([]), do: []

  def nest_by_depth([first | rest]) do
    {children, siblings} = Enum.split_while(rest, &(&1.depth > first.depth))
    [Map.put(first, :children, nest_by_depth(children)) | nest_by_depth(siblings)]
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
  A stop before the skills to learn: a passed stop (grey) or "you are here" (yellow).
  The rail is grey up to "you are here" and green after it. `first` and `last`
  end the rail at the marker.
  """
  attr :kind, :atom, required: true, values: [:passed, :here]
  attr :first, :boolean, default: false
  attr :last, :boolean, default: false
  attr :rest, :global
  slot :inner_block, required: true

  def stop(assigns) do
    ~H"""
    <li class="relative grid grid-cols-[2rem_1fr] gap-x-4" {@rest}>
      <span
        :if={!@first}
        aria-hidden="true"
        class="absolute top-0 left-4 h-3 w-1 -translate-x-1/2 bg-base-content/20"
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
  Flattens nodes into rows, each with what to draw in the columns to its left.

  Every column is 2rem wide, the width of the main line's column. A row at depth
  `d` has `guides` for columns `0..d-2` (`:line` where an ancestor's branch goes
  on below it), a `connector` in column `d-1` (`:tee` when a sibling or the main
  line follows, `:elbow` when this is the last branch), and its own marker in
  column `d`. `up` joins a root to the main line above it, and `down` carries
  the line on to the row's children or the next root.
  """
  def line_rows(nodes) do
    last = length(nodes) - 1

    nodes
    |> Enum.with_index()
    |> Enum.flat_map(fn {node, i} -> rows(node, 0, [], nil, i < last) end)
  end

  defp rows(%{children: children} = node, depth, guides, connector, line_goes_on?) do
    row =
      node
      |> Map.drop([:children])
      |> Map.merge(%{
        needed_for: Enum.map(children, & &1.skill.name),
        depth: depth,
        guides: guides,
        connector: connector,
        up: depth == 0,
        down: children != [] or line_goes_on?
      })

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
  One skill on the line, drawn from the columns `line_rows/1` worked out.
  `start` marks the first skill to learn with a pulse and a label.
  """
  attr :row, :map, required: true
  attr :last, :boolean, default: false
  attr :start, :boolean, default: false
  attr :rest, :global

  def line_row(assigns) do
    ~H"""
    <li
      class="relative flex"
      data-kind={if @row.goal?, do: "goal", else: "prerequisite"}
      data-depth={@row.depth}
      {@rest}
    >
      <span :for={guide <- @row.guides} class="relative w-8 shrink-0" aria-hidden="true">
        <span :if={guide == :line} class="absolute inset-y-0 left-4 w-1 -translate-x-1/2 bg-primary" />
      </span>
      <span :if={@row.connector} class="relative w-8 shrink-0" aria-hidden="true">
        <%!-- Where the line goes on past this branch it stays one straight stroke,
             and the branch curves off it, like a junction on a metro map. --%>
        <span
          :if={@row.connector == :tee}
          class="absolute inset-y-0 left-4 w-1 -translate-x-1/2 bg-primary"
        />
        <span class="absolute top-0 right-0 left-[calc(1rem-2px)] h-[calc(0.75rem+2px)] rounded-bl-[10px] border-b-4 border-l-4 border-primary" />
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
            class="absolute size-5 rounded-full bg-primary/40 motion-safe:animate-ping motion-safe:[animation-delay:var(--draw-time)]"
          />
          <span class={[
            "relative block rounded-full border-primary bg-base-100",
            if(@row.goal?, do: "size-5 border-[5px]", else: "size-3.5 border-[3px]")
          ]} />
        </span>
      </span>
      <div class={["min-w-0 flex-1 pl-4", !@last && "pb-7"]}>
        <div class="-mt-1.5 flex items-center gap-3">
          <.skill_icon name={@row.skill.name} />
          <div class="min-w-0 flex-1">
            <h2 class="flex items-center gap-2 text-lg font-semibold">
              <span class="truncate" data-skill-name>{@row.skill.name}</span>
              <span
                :if={@start}
                id="start-here"
                class="shrink-0 rounded-full bg-secondary px-2 py-0.5 text-xs font-semibold text-secondary-content"
              >
                Start here
              </span>
            </h2>
            <p class="text-sm text-base-content/60" data-reason>{reason_text(@row)}</p>
          </div>
          <span
            :if={@row.hours}
            class="shrink-0 rounded-full border border-base-300 px-2.5 py-0.5 text-sm tabular-nums"
            data-hours
          >
            {@row.hours} h
          </span>
        </div>
        <p
          :if={hint = builds_on_text(@row.builds_on)}
          class="mt-2 ml-12 inline-flex items-center gap-2 rounded-full bg-base-200 py-0.5 pr-3 pl-0.5 text-sm"
        >
          <.skill_icon name={elem(@row.builds_on, 1).name} size={:sm} />
          {hint}
        </p>
      </div>
    </li>
    """
  end

  @doc """
  Why a skill is on the line, naming every skill on the line that builds on it:
  "Needed first for Express.js and Next.js".
  """
  def reason_text(%{goal?: true, needed_for: []}), do: "Goal"

  def reason_text(%{goal?: true, needed_for: names}),
    do: "Goal, and needed first for #{join_names(names)}"

  def reason_text(%{needed_for: []}), do: "Needed first"
  def reason_text(%{needed_for: names}), do: "Needed first for #{join_names(names)}"

  defp join_names([one]), do: one
  defp join_names(names), do: "#{Enum.join(Enum.drop(names, -1), ", ")} and #{List.last(names)}"

  @doc "What a skill builds on, in words, or nil."
  def builds_on_text({:sibling, skill}), do: "Similar to #{skill.name}, which you know"
  def builds_on_text({:parent, skill}), do: "Builds on #{skill.name}, which you know"
  def builds_on_text(nil), do: nil

  @doc "A count with the right word: \"1 goal\", \"3 goals\"."
  def count(1, singular, _plural), do: "1 #{singular}"
  def count(n, _singular, plural), do: "#{n} #{plural}"
end
