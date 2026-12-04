defmodule LearningPath.Skills do
  @moduledoc """
  The skills context: access to the skill graph from the starter kit.

  The graph is static data, so it is loaded once at boot and kept in
  `:persistent_term`, where reads are cheap and need no process.
  """

  alias LearningPath.Skills.{Graph, Skill}

  @term_key {__MODULE__, :graph}

  @doc "Loads the graph from `priv/data/skills.json`. Raises if the file is broken, so a bad file stops the boot."
  @spec load!() :: :ok
  def load!(path \\ default_path()) do
    case Graph.load(path) do
      {:ok, graph} -> :persistent_term.put(@term_key, graph)
      {:error, reason} -> raise "could not load skill graph from #{path}: #{inspect(reason)}"
    end
  end

  @spec graph() :: Graph.t()
  def graph, do: :persistent_term.get(@term_key)

  @spec list_skills() :: [Skill.t()]
  def list_skills, do: Graph.skills(graph())

  @spec fetch_skill(Skill.id()) :: {:ok, Skill.t()} | :error
  def fetch_skill(id), do: Graph.fetch(graph(), id)

  @spec find_skill_by_name(String.t()) :: {:ok, Skill.t()} | :error
  def find_skill_by_name(name), do: Graph.find_by_name(graph(), name)

  defp default_path, do: Application.app_dir(:learning_path, "priv/data/skills.json")
end
