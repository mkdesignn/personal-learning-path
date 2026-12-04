# Personal Learning Path

You enter your current skills and a goal. The service shows which skills you're missing, gives you a step-by-step path to learn them, and tracks your progress.

**Stack:** Elixir (Phoenix, Ecto, SQLite) with a Rust core called through Rustler.

## Layout

- `lib/`: the Elixir app (web pages, storage, LLM calls)
- `native/path_core/`: the Rust core (skill graph, gap analysis, path order)
- `priv/data/skills.json`: the skill graph from the challenge starter kit
- `.worklog/README.md`: decision log

## Run it locally

You need Elixir 1.18+ (with Erlang/OTP) and a stable Rust toolchain.

```sh
mix setup        # deps, database, assets
mix phx.server   # http://localhost:4000
```

The Rust crate compiles automatically on `mix compile`.

## Tests

```sh
mix test
cargo test --manifest-path native/path_core/Cargo.toml
```
