defmodule LearningPathWeb.Router do
  use LearningPathWeb, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_flash
    plug :put_root_layout, html: {LearningPathWeb.Layouts, :root}
    plug :protect_from_forgery_or_go_back
    plug :put_secure_browser_headers
  end

  # A form sent from a page opened in an older session fails the CSRF check.
  # In dev that happens after every server restart, as the session secret is
  # new each time. Instead of an error page, go back to the page the form was
  # on, which now has a fresh token, and say so. Nothing was changed.
  defp protect_from_forgery_or_go_back(conn, opts) do
    protect_from_forgery(conn, opts)
  rescue
    Plug.CSRFProtection.InvalidCSRFTokenError ->
      conn
      |> put_flash(:error, "This page had expired, so nothing was changed. Please try again.")
      |> redirect(to: back_path(conn))
      |> halt()
  end

  # Only the path of the page we came from, and only from this site, so the
  # Referer header can't send anyone elsewhere.
  defp back_path(conn) do
    with [referer] <- get_req_header(conn, "referer"),
         %URI{host: host, path: "/" <> _ = path} = uri <- URI.parse(referer),
         true <- host == conn.host do
      if uri.query, do: path <> "?" <> uri.query, else: path
    else
      _ -> "/"
    end
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/", LearningPathWeb do
    pipe_through :browser

    get "/", PageController, :home

    resources "/profiles", ProfileController do
      resources "/gaps", GapController, only: [:create, :delete]

      resources "/path", PathController, only: [:create, :show, :update], singleton: true do
        resources "/session", DailySessionController, only: [:create], singleton: true

        resources "/steps", PathStepController, only: [:update] do
          resources "/plan", StudyPlanController, only: [:create], singleton: true
          resources "/debate", DebateController, only: [:create], singleton: true
        end
      end
    end
  end

  # Other scopes may use custom stacks.
  # scope "/api", LearningPathWeb do
  #   pipe_through :api
  # end
end
