defmodule LearningPath.Paths.Path do
  @moduledoc """
  A learning path for one profile: its missing skills as ordered steps.
  """

  use Ecto.Schema

  alias LearningPath.Paths.Step
  alias LearningPath.Profiles.Profile

  schema "paths" do
    field :total_hours, :integer

    belongs_to :profile, Profile
    has_many :steps, Step, preload_order: [asc: :position]

    timestamps(type: :utc_datetime)
  end

  @type t :: %__MODULE__{}
end
