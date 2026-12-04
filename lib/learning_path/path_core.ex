defmodule LearningPath.PathCore do
  @moduledoc """
  Bridge to the Rust core in `native/path_core`, which holds the skill graph logic.
  """

  use Rustler, otp_app: :learning_path, crate: "path_core"

  @spec add(integer(), integer()) :: integer()
  def add(_a, _b), do: :erlang.nif_error(:nif_not_loaded)
end
