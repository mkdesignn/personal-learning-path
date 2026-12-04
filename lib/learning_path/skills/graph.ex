defmodule LearningPath.Skills.Graph do
  @moduledoc """
  The skill graph from the starter kit: a forest where each skill may have one parent.

  Built once from JSON and validated, so the rest of the app can assume every
  `parent_id` points at a known skill and no skill is its own ancestor.
  """

  alias LearningPath.Skills.Skill

  defstruct skills: %{}, children: %{}

  @type t :: %__MODULE__{
          skills: %{Skill.id() => Skill.t()},
          children: %{Skill.id() => [Skill.id()]}
        }

  @type error ::
          :invalid_json
          | {:invalid_entry, term()}
          | {:duplicate_id, Skill.id()}
          | {:unknown_parent, Skill.id(), Skill.id()}
          | {:cycle, Skill.id()}

  @doc "Reads and validates a skill graph from a JSON file."
  @spec load(Path.t()) :: {:ok, t()} | {:error, error() | File.posix()}
  def load(path) do
    with {:ok, body} <- File.read(path) do
      from_json(body)
    end
  end

  @spec from_json(String.t()) :: {:ok, t()} | {:error, error()}
  def from_json(body) do
    case Jason.decode(body) do
      {:ok, entries} when is_list(entries) -> from_entries(entries)
      _ -> {:error, :invalid_json}
    end
  end

  @doc """
  Builds a graph from decoded entries shaped like
  `%{"id" => 26, "name" => "TypeScript", "parent_id" => 7}`.
  """
  @spec from_entries([map()]) :: {:ok, t()} | {:error, error()}
  def from_entries(entries) do
    with {:ok, skills} <- parse_entries(entries),
         {:ok, by_id} <- index(skills),
         :ok <- check_parents(by_id),
         :ok <- check_cycles(by_id) do
      {:ok, %__MODULE__{skills: by_id, children: group_children(skills)}}
    end
  end

  @spec fetch(t(), Skill.id()) :: {:ok, Skill.t()} | :error
  def fetch(%__MODULE__{skills: skills}, id), do: Map.fetch(skills, id)

  @spec skills(t()) :: [Skill.t()]
  def skills(%__MODULE__{skills: skills}), do: skills |> Map.values() |> Enum.sort_by(& &1.name)

  @spec children(t(), Skill.id()) :: [Skill.t()]
  def children(%__MODULE__{} = graph, id) do
    graph.children |> Map.get(id, []) |> Enum.map(&Map.fetch!(graph.skills, &1))
  end

  @doc "Ancestors of a skill, closest first: TypeScript gives `[JavaScript]`."
  @spec ancestors(t(), Skill.id()) :: [Skill.t()]
  def ancestors(%__MODULE__{skills: skills} = graph, id) do
    case Map.fetch(skills, id) do
      {:ok, %Skill{parent_id: nil}} -> []
      {:ok, %Skill{parent_id: parent_id}} -> [skills[parent_id] | ancestors(graph, parent_id)]
      :error -> []
    end
  end

  @doc "Finds a skill by name, ignoring case and surrounding spaces."
  @spec find_by_name(t(), String.t()) :: {:ok, Skill.t()} | :error
  def find_by_name(%__MODULE__{skills: skills}, name) do
    wanted = normalize(name)

    case Enum.find(Map.values(skills), &(normalize(&1.name) == wanted)) do
      nil -> :error
      skill -> {:ok, skill}
    end
  end

  defp normalize(name), do: name |> String.trim() |> String.downcase()

  defp parse_entries(entries) do
    Enum.reduce_while(entries, {:ok, []}, fn entry, {:ok, acc} ->
      case parse_entry(entry) do
        {:ok, skill} -> {:cont, {:ok, [skill | acc]}}
        :error -> {:halt, {:error, {:invalid_entry, entry}}}
      end
    end)
    |> case do
      {:ok, skills} -> {:ok, Enum.reverse(skills)}
      error -> error
    end
  end

  defp parse_entry(%{"id" => id, "name" => name} = entry)
       when is_integer(id) and id > 0 and is_binary(name) and name != "" do
    case Map.get(entry, "parent_id") do
      nil ->
        {:ok, %Skill{id: id, name: name}}

      parent_id when is_integer(parent_id) ->
        {:ok, %Skill{id: id, name: name, parent_id: parent_id}}

      _ ->
        :error
    end
  end

  defp parse_entry(_entry), do: :error

  defp index(skills) do
    Enum.reduce_while(skills, {:ok, %{}}, fn skill, {:ok, acc} ->
      if Map.has_key?(acc, skill.id) do
        {:halt, {:error, {:duplicate_id, skill.id}}}
      else
        {:cont, {:ok, Map.put(acc, skill.id, skill)}}
      end
    end)
  end

  defp check_parents(by_id) do
    case Enum.find(Map.values(by_id), &(&1.parent_id && not Map.has_key?(by_id, &1.parent_id))) do
      nil -> :ok
      skill -> {:error, {:unknown_parent, skill.id, skill.parent_id}}
    end
  end

  defp check_cycles(by_id) do
    case Enum.find(Map.keys(by_id), &in_cycle?(by_id, &1)) do
      nil -> :ok
      id -> {:error, {:cycle, id}}
    end
  end

  defp in_cycle?(by_id, id), do: walk_up(by_id, by_id[id].parent_id, MapSet.new([id]))

  defp walk_up(_by_id, nil, _seen), do: false

  defp walk_up(by_id, id, seen) do
    MapSet.member?(seen, id) or walk_up(by_id, by_id[id].parent_id, MapSet.put(seen, id))
  end

  defp group_children(skills) do
    skills
    |> Enum.filter(& &1.parent_id)
    |> Enum.group_by(& &1.parent_id, & &1.id)
  end
end
