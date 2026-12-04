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

  alias LearningPath.Skills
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
    <span
      data-skill-icon
      class={[
        "flex shrink-0 items-center justify-center bg-white ring-1 ring-base-300",
        @size == :md && "size-9 rounded-lg",
        @size == :sm && "size-6 rounded-full"
      ]}
    >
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
  A stop before the skills to learn: a passed stop (green, ground you have) or
  "you are here" (yellow). The rail into it is green, as it is reached. The rail
  out of it takes the colour of what comes next: `down` is `:done` (green) or
  `:todo` (grey), by default green after a passed stop and grey after "you are
  here". `first` and `last` end the rail at the marker.
  """
  attr :kind, :atom, required: true, values: [:passed, :here]
  attr :down, :atom, default: nil, values: [nil, :done, :todo]
  attr :first, :boolean, default: false
  attr :last, :boolean, default: false
  attr :rest, :global
  slot :inner_block, required: true

  def stop(assigns) do
    assigns =
      assign(assigns, :down, assigns.down || if(assigns.kind == :passed, do: :done, else: :todo))

    ~H"""
    <li class="relative grid grid-cols-[2rem_1fr] gap-x-4" {@rest}>
      <span
        :if={!@first}
        aria-hidden="true"
        class="absolute top-0 left-4 h-3 w-1 -translate-x-1/2 bg-primary"
      />
      <span
        :if={!@last}
        aria-hidden="true"
        class={[
          "absolute top-3 bottom-0 left-4 w-1 -translate-x-1/2",
          rail_color(@down)
        ]}
      />
      <span class="relative z-10 flex h-6 items-center justify-center" aria-hidden="true">
        <span class={[
          "block rounded-full",
          @kind == :passed && "size-3.5 bg-primary",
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
  `d` has `guides` for columns `0..d-2`, a `connector` in column `d-1`, and its
  own marker in column `d`:

  * a guide is `{:line, status}` where an ancestor's branch goes on past this
    row, or `:blank`;
  * the connector is `{:tee, status}` when a sibling or the main line follows,
    or `:elbow` when this is the last branch;
  * `up` joins a root to the main line above it, and `down_status` carries the
    line on to the row's first child or the next root (nil when the line ends).

  Each piece of line takes the status of the stop it leads to, so the line is
  green where it leads to a done step and grey where it leads to one still to do.
  """
  def line_rows(nodes) do
    nodes
    |> with_next_status()
    |> Enum.flat_map(fn {node, after_status} -> rows(node, 0, [], nil, after_status) end)
  end

  # Pairs each node with the status of the node after it, or :end for the last.
  defp with_next_status(nodes) do
    Enum.zip(nodes, Enum.map(tl(nodes ++ [nil]), &((&1 && status_of(&1)) || :end)))
    |> Enum.map(fn {node, next} -> {node, if(next == :end, do: nil, else: next)} end)
  end

  defp status_of(node), do: Map.get(node, :status) || :todo

  defp rows(%{children: children} = node, depth, guides, connector, after_status) do
    down_status =
      case children do
        [first | _] -> status_of(first)
        [] -> after_status
      end

    row =
      node
      |> Map.drop([:children])
      |> Map.merge(%{
        needed_for: Enum.map(children, & &1.skill.name),
        depth: depth,
        guides: guides,
        connector: connector,
        up: depth == 0,
        status: status_of(node),
        down_status: down_status
      })

    child_guides =
      case {depth, connector} do
        {0, _} -> []
        {_, {:tee, status}} -> guides ++ [{:line, status}]
        _ -> guides ++ [:blank]
      end

    child_rows =
      children
      |> with_next_status()
      |> Enum.flat_map(fn {child, next_sibling_status} ->
        # After the last child, the parent's column only goes on for a root,
        # where the main line runs on to the next root.
        continue_status = next_sibling_status || if(depth == 0, do: after_status)
        child_connector = if continue_status, do: {:tee, continue_status}, else: :elbow
        rows(child, depth + 1, child_guides, child_connector, nil)
      end)

    [row | child_rows]
  end

  @doc false
  def rail_color(:done), do: "bg-primary"
  def rail_color(_status), do: "bg-(--todo-line)"

  @doc """
  One skill on the line, drawn from the columns `line_rows/1` worked out.

  `status` sets the marker and colours: `:todo` and `:locked` are grey rings
  (locked dims the name and hints, not the actions), `:next` is a pulsing
  yellow ring where you are now, and `:done` is a green stop with a check, like
  the progress bar: green is what you have, grey what is left. `badge` is a short label next to the name, like "Start here".
  """
  attr :row, :map, required: true
  attr :last, :boolean, default: false
  attr :status, :atom, default: :todo, values: [:todo, :next, :done, :locked]
  attr :badge, :string, default: nil
  attr :rest, :global
  slot :actions

  def line_row(assigns) do
    assigns =
      assign(assigns,
        rail: rail_color(assigns.status),
        corner: if(assigns.status == :done, do: "border-primary", else: "border-(--todo-line)")
      )

    ~H"""
    <li
      class="relative flex"
      data-kind={if @row.goal?, do: "goal", else: "prerequisite"}
      data-depth={@row.depth}
      data-status={@status}
      {@rest}
    >
      <span :for={guide <- @row.guides} class="relative w-8 shrink-0" aria-hidden="true">
        <span
          :if={match?({:line, _}, guide)}
          class={["absolute inset-y-0 left-4 w-1 -translate-x-1/2", rail_color(elem(guide, 1))]}
        />
      </span>
      <span :if={@row.connector} class="relative w-8 shrink-0" aria-hidden="true">
        <%!-- Where the line goes on past this branch it stays one straight stroke,
             and the branch curves off it, like a junction on a metro map. --%>
        <span
          :if={match?({:tee, _}, @row.connector)}
          class={[
            "absolute inset-y-0 left-4 w-1 -translate-x-1/2",
            rail_color(elem(@row.connector, 1))
          ]}
        />
        <span class={[
          "absolute top-0 right-0 left-[calc(1rem-2px)] h-[calc(0.75rem+2px)] rounded-bl-[10px] border-b-4 border-l-4",
          @corner
        ]} />
      </span>
      <span class="relative w-8 shrink-0" aria-hidden="true">
        <span :if={@row.up} class={["absolute top-0 left-4 h-3 w-1 -translate-x-1/2", @rail]} />
        <span
          :if={@row.connector}
          class={["absolute top-3 left-0 h-1 w-4 -translate-y-1/2", @rail]}
        />
        <span
          :if={@row.down_status}
          class={["absolute top-3 bottom-0 left-4 w-1 -translate-x-1/2", rail_color(@row.down_status)]}
        />
        <span class="relative z-10 flex h-6 items-center justify-center" data-marker>
          <span
            :if={@status == :next}
            class="absolute size-5 rounded-full bg-secondary/50 motion-safe:animate-ping motion-safe:[animation-delay:var(--draw-time)]"
          />
          <%= case @status do %>
            <% :done -> %>
              <span class="relative flex size-5 items-center justify-center rounded-full bg-primary text-primary-content">
                <.icon name="hero-check-micro" class="size-3.5" />
              </span>
            <% :next -> %>
              <span class={[
                "relative block rounded-full border-secondary bg-base-100",
                if(@row.goal?, do: "size-5 border-[5px]", else: "size-4 border-4")
              ]} />
            <% _ -> %>
              <span class={[
                "relative block rounded-full border-(--todo-stop) bg-base-100",
                if(@row.goal?, do: "size-5 border-[5px]", else: "size-3.5 border-[3px]")
              ]} />
          <% end %>
        </span>
      </span>
      <div class={["min-w-0 flex-1 pl-4", !@last && "pb-7"]}>
        <%!-- A locked step fades its name and hints, not its buttons: a study
             plan can be asked for before the step opens. --%>
        <div class={["-mt-1.5 flex items-center gap-3", @status == :locked && "opacity-60"]}>
          <.skill_icon name={@row.skill.name} />
          <div class="min-w-0 flex-1">
            <h2 class="flex items-center gap-2 text-lg font-semibold">
              <span class="truncate" data-skill-name>
                {@row.skill.name}
              </span>
              <span
                :if={@badge}
                id="start-here"
                class="inline-flex h-5 shrink-0 items-center rounded-full bg-secondary px-2 pt-px text-xs leading-none font-semibold text-secondary-content"
              >
                <%!-- Overpass sits high in its line box: pt-px puts the letters in the
                     middle of the pill. --%>
                {@badge}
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
          class={[
            "mt-2 ml-12 inline-flex items-center gap-2 rounded-full bg-base-200 py-0.5 pr-3 pl-0.5 text-sm",
            @status == :locked && "opacity-60"
          ]}
        >
          <.skill_icon name={elem(@row.builds_on, 1).name} size={:sm} />
          {hint}
        </p>
        <div :if={@actions != []} class="mt-3 ml-12">
          {render_slot(@actions)}
        </div>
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
    do: "Goal, and needed first for #{Skills.join_names(names)}"

  def reason_text(%{needed_for: []}), do: "Needed first"
  def reason_text(%{needed_for: names}), do: "Needed first for #{Skills.join_names(names)}"

  @doc "What a skill builds on, in words, or nil."
  def builds_on_text({:sibling, skill}), do: "Similar to #{skill.name}, which you know"
  def builds_on_text({:parent, skill}), do: "Builds on #{skill.name}, which you know"
  def builds_on_text(nil), do: nil

  @doc "A count with the right word: \"1 goal\", \"3 goals\"."
  def count(1, singular, _plural), do: "1 #{singular}"
  def count(n, _singular, plural), do: "#{n} #{plural}"
end
