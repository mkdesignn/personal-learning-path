defmodule LearningPathWeb.ErrorHTML do
  @moduledoc """
  Error pages for HTML requests (see `render_errors` in config/config.exs).

  404 and 500 have their own page in the app's style. Other statuses fall
  back to the plain status text, like "Forbidden".
  """
  use LearningPathWeb, :html

  embed_templates "error_html/*"

  def render(template, _assigns) do
    Phoenix.Controller.status_message_from_template(template)
  end

  @doc """
  A whole page for an error. Errors render without the app layout, so this
  brings its own head, styles and logo.
  """
  attr :title, :string, required: true
  attr :code, :integer, required: true
  slot :inner_block, required: true

  def error_page(assigns) do
    ~H"""
    <!DOCTYPE html>
    <html lang="en">
      <head>
        <meta charset="utf-8" />
        <meta name="viewport" content="width=device-width, initial-scale=1" />
        <title>{@title} · Learning Path</title>
        <link rel="stylesheet" href={~p"/assets/css/app.css"} />
      </head>
      <body class="flex min-h-screen items-center justify-center bg-base-100 px-6 text-base-content antialiased">
        <main id="error-page" class="max-w-md text-center" data-status={@code}>
          <LearningPathWeb.Layouts.route_mark class="mx-auto h-9 w-16" />
          <p class="mt-6 text-sm font-semibold tabular-nums text-primary">{@code}</p>
          <h1 class="mt-1 text-3xl font-bold tracking-tight">{@title}</h1>
          <p class="mt-3 text-base-content/70">{render_slot(@inner_block)}</p>
          <div class="mt-8 flex flex-wrap justify-center gap-3">
            <a href={~p"/profiles"} class="btn btn-primary">See all profiles</a>
            <a href={~p"/"} class="btn btn-ghost">Go to the start</a>
          </div>
        </main>
      </body>
    </html>
    """
  end
end
