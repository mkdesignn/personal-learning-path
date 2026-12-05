# Personal Learning Path

You enter your current skills and a goal. The service shows which skills you're missing, gives you a step-by-step path to learn them, and tracks your progress.

Short on time? Pick the "20 min a day" pace: the path page then shows one
session for today, taken from the step's study plan. A missed day adds no
work: the next session is just the next one, and the finish date moves.

**Stack:** Elixir (Phoenix, Ecto, SQLite).

## Layout

- `lib/learning_path/`: the core: skill graph, gap analysis, path, progress, LLM calls
- `lib/learning_path_web/`: the web pages
- `priv/data/skills.json`: the skill graph from the challenge starter kit
- `.worklog/README.md`: decision log

## Run it with Docker (easiest)

You only need [Docker](https://docs.docker.com/get-docker/), running.

```sh
./run.sh                           # http://localhost:4000
GEMINI_API_KEY=your-key ./run.sh   # the same, with study plans by Gemini
PORT=8080 ./run.sh                 # on another port
```

The first build takes a few minutes. Your data is kept in the Docker volume
`learning-path-data` between runs; `docker volume rm learning-path-data`
starts over. Without a Gemini key everything works, and study plans come from
the skill graph.

## Run it without Docker

You need Elixir 1.20 and Erlang/OTP 29 (`.tool-versions` has the exact
versions, for asdf or mise).

```sh
mix setup        # deps, database, assets
mix phx.server   # http://localhost:4000
```

## Gemini (optional)

Each step on a path can get a study plan written by Gemini, with what you can
skip because you know it from a similar skill or another language. On a locked
step you can also say why you want to start it first, and Gemini argues with
you about the order before you open it early. Set your key in the environment
before you start the server:

```sh
export GEMINI_API_KEY=your-key   # never put it in code or config files
export GEMINI_MODEL=gemini-3.5-flash-lite   # optional, this is the default
mix phx.server
```

Calls go through `LearningPath.LLM`, which checks the key, sets the time
limit and catches crashes for any provider. Gemini (`LearningPath.LLM.Gemini`) is the only one
so far; another needs one module with `request/4` and `name/0`.

When Gemini is busy (503 or 429) the call is retried twice. Without a key, or
when Gemini is slow (over 12 seconds), down, or answers in a shape the app
doesn't accept, you still get a plan, or an answer about the order. It is
built from the skill graph instead, the page says so, and you can ask Gemini
again later.

## Tests

```sh
mix test
```
