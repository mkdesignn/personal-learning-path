defmodule LearningPath.Skills do
  @moduledoc """
  The skills context: access to the skill graph from the starter kit.

  The graph is static data, so it is loaded once at boot and kept in
  `:persistent_term`, where reads are cheap and need no process.
  """

  alias LearningPath.Skills.{GapAnalysis, Graph, Skill}

  @term_key {__MODULE__, :graph}

  # The graph has no kinds, so the programming languages in it are named here.
  # Most sit at the top of the graph, so the graph alone never links them, but
  # what you know from one carries over to the next.
  @languages ~w(C# C++ Dart Golang Java JavaScript Kotlin PHP Python TypeScript)

  @doc "Loads the graph from `priv/data/skills.json`. Raises if the file is broken, so a bad file stops the boot."
  @spec load!(Path.t()) :: :ok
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

  @doc """
  The skills for a list of ids, in the same order. Ids no longer in the graph
  are left out, so data saved before the graph changed still shows.
  """
  @spec fetch_skills([Skill.id()]) :: [Skill.t()]
  def fetch_skills(ids), do: for(id <- ids, {:ok, skill} <- [fetch_skill(id)], do: skill)

  @doc "A skill's name, or nil if the id is not in the graph."
  @spec name(Skill.id()) :: String.t() | nil
  def name(id) do
    case fetch_skill(id) do
      {:ok, skill} -> skill.name
      :error -> nil
    end
  end

  @doc ~S"""
  Names joined for a sentence: "Node.js", "Node.js and Express.js",
  "JavaScript, Node.js and Express.js".
  """
  @spec join_names([String.t()]) :: String.t()
  def join_names([]), do: ""
  def join_names([one]), do: one
  def join_names(names), do: "#{Enum.join(Enum.drop(names, -1), ", ")} and #{List.last(names)}"

  @doc "Whether a skill name is a programming language, like PHP or Python."
  @spec language?(String.t()) :: boolean()
  def language?(name), do: name in @languages

  @spec find_skill_by_name(String.t()) :: {:ok, Skill.t()} | :error
  def find_skill_by_name(name), do: Graph.find_by_name(graph(), name)

  @doc "How deep a skill sits in the graph: 0 for a top-level skill like JavaScript."
  @spec level(Skill.id()) :: non_neg_integer()
  def level(id), do: graph() |> Graph.ancestors(id) |> length()

  @doc "Missing skills for a goal, parents first. See `LearningPath.Skills.GapAnalysis`."
  @spec analyze_gaps(Enumerable.t(Skill.id()), [Skill.id()]) ::
          {:ok, GapAnalysis.t()} | {:error, {:unknown_skill, Skill.id()}}
  def analyze_gaps(known_ids, goal_ids), do: GapAnalysis.analyze(graph(), known_ids, goal_ids)

  defp default_path, do: Application.app_dir(:learning_path, "priv/data/skills.json")
end
