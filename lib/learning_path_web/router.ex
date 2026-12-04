defmodule LearningPathWeb.Router do
  use LearningPathWeb, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {LearningPathWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/", LearningPathWeb do
    pipe_through :browser

    get "/", PageController, :home

    resources "/profiles", ProfileController, except: [:delete] do
      resources "/gaps", GapController, only: [:create, :delete]

      resources "/path", PathController, only: [:create, :show], singleton: true do
        resources "/steps", PathStepController, only: [:update] do
          resources "/plan", StudyPlanController, only: [:create], singleton: true
        end
      end
    end
  end

  # Other scopes may use custom stacks.
  # scope "/api", LearningPathWeb do
  #   pipe_through :api
  # end
end
