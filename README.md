# Personal Learning Path

You enter your current skills and a goal. The service shows which skills you're missing, gives you a step-by-step path to learn them, and tracks your progress.

**Stack:** Elixir (Phoenix, Ecto, SQLite).

## Layout

- `lib/learning_path/`: the core: skill graph, gap analysis, path, progress, LLM calls
- `lib/learning_path_web/`: the web pages
- `priv/data/skills.json`: the skill graph from the challenge starter kit
- `.worklog/README.md`: decision log

## Run it locally

You need Elixir 1.18+ (with Erlang/OTP).

```sh
mix setup        # deps, database, assets
mix phx.server   # http://localhost:4000
```

## Tests

```sh
mix test
```
