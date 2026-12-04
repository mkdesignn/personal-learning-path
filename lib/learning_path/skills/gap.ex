defmodule LearningPath.Skills.Gap do
  @moduledoc """
  One skill missing for a goal.

  * `reason` says why it's needed: it is a goal skill, or a parent that a later skill builds on.
  * `builds_on` points at a skill the developer already knows that makes this one easier:
    its parent (PostgreSQL after SQL) or a sibling (PostgreSQL after MySQL).
  """

  alias LearningPath.Skills.Skill

  @enforce_keys [:skill, :reason]
  defstruct [:skill, :reason, :builds_on]

  @type reason :: :goal | {:prerequisite_for, Skill.t()}
  @type builds_on :: nil | {:parent, Skill.t()} | {:sibling, Skill.t()}
  @type t :: %__MODULE__{skill: Skill.t(), reason: reason(), builds_on: builds_on()}
end
