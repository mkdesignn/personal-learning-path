defmodule LearningPath.Paths.Path do
  @moduledoc """
  A learning path for one profile: its missing skills as ordered steps.

  `last_change` records the last rebuild after the profile changed, as
  `%{"added" => [skill_id], "removed" => [skill_id], "kept_done" => n, "at" => iso8601}`,
  or nil if the path never changed.
  """

  use Ecto.Schema

  alias LearningPath.Paths.Step
  alias LearningPath.Profiles.Profile

  schema "paths" do
    field :total_hours, :integer
    field :last_change, :map

    belongs_to :profile, Profile
    has_many :steps, Step, preload_order: [asc: :position]

    timestamps(type: :utc_datetime)
  end

  @type t :: %__MODULE__{}
end
