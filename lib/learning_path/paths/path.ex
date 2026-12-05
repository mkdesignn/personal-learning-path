defmodule LearningPath.Paths.Path do
  @moduledoc """
  A learning path for one profile: its missing skills as ordered steps.

  `changes` lists the last rebuilds after the profile changed, newest first
  (at most `changes_kept/0`), each as `%{"added" => [skill_id], "removed" => [skill_id],
  "kept_done" => n, "next_before" => skill_id | nil, "next_after" => skill_id | nil,
  "at" => iso8601}`. Changes saved before "next_*" was added have no such keys.

  The pace is `hours_per_week`, or one session a workday when `minutes_a_day`
  is set (see `LearningPath.Paths.Daily`). `last_session_on` is the last day a
  daily session was done.
  """

  use Ecto.Schema

  alias LearningPath.Paths.Step
  alias LearningPath.Profiles.Profile

  schema "paths" do
    field :total_hours, :integer
    field :changes, {:array, :map}, default: []
    field :hours_per_week, :integer, default: 10
    field :minutes_a_day, :integer
    field :last_session_on, :date

    belongs_to :profile, Profile
    has_many :steps, Step, preload_order: [asc: :position]

    timestamps(type: :utc_datetime)
  end

  @type t :: %__MODULE__{}

  @doc "How many changes a path keeps."
  def changes_kept, do: 5
end
