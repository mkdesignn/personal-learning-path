defmodule LearningPath.ProfilesFixtures do
  @moduledoc "Profile attributes for tests, with the required fields filled in."

  @doc "Valid profile params, with `attrs` (string keys) on top."
  def profile_attrs(attrs \\ %{}) do
    Map.merge(
      %{
        "name" => "Ada",
        "experience_years" => 4,
        "goal_kind" => "stack",
        "goal_description" => "Move to the JavaScript stack"
      },
      attrs
    )
  end
end
