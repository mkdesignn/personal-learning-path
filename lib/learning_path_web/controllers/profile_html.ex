defmodule LearningPathWeb.ProfileHTML do
  @moduledoc """
  Pages rendered by `LearningPathWeb.ProfileController`.
  """
  use LearningPathWeb, :html

  embed_templates "profile_html/*"

  @doc """
  A grid of checkboxes, one per skill, for a field that holds a list of skill ids.
  """
  attr :field, Phoenix.HTML.FormField, required: true
  attr :skills, :list, required: true
  attr :label, :string, required: true
  attr :hint, :string, default: nil

  def skill_picker(assigns) do
    selected = assigns.field.value |> List.wrap() |> MapSet.new(&to_string/1)

    # Not `used_input?/1`: an empty checkbox group sends no param at all, and its
    # error must still show. Changeset forms only carry errors after a submit.
    assigns =
      assign(assigns,
        selected: selected,
        errors: Enum.map(assigns.field.errors, &translate_error/1)
      )

    ~H"""
    <fieldset id={@field.id} class="fieldset">
      <legend class="fieldset-legend text-base">{@label}</legend>
      <p :if={@hint} class="text-sm text-base-content/70 mb-2">{@hint}</p>
      <div class="grid grid-cols-2 sm:grid-cols-3 md:grid-cols-4 gap-x-4 gap-y-1">
        <label
          :for={skill <- @skills}
          class="flex items-center gap-2 text-sm cursor-pointer rounded px-1 py-0.5 hover:bg-base-200"
        >
          <input
            type="checkbox"
            id={"#{@field.id}_#{skill.id}"}
            name={@field.name <> "[]"}
            value={skill.id}
            checked={MapSet.member?(@selected, to_string(skill.id))}
            class="checkbox checkbox-sm"
          />
          {skill.name}
        </label>
      </div>
      <p :for={msg <- @errors} class="mt-1.5 flex gap-2 items-center text-sm text-error">
        <.icon name="hero-exclamation-circle" class="size-5" />
        {msg}
      </p>
    </fieldset>
    """
  end
end
