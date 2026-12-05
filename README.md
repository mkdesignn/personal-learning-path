# Personal Learning Path

You enter your current skills and a goal. The service shows which skills you're missing, gives you a step-by-step path to learn them, and tracks your progress.

**Stack:** Elixir (Phoenix, Ecto, SQLite).

**Demo video (3 min):** https://www.youtube.com/watch?v=wojKUHv41iY

## What it does

The five core parts:

1. **Skill profile:** your name, years as a developer, the skills you know with
   a level for each, and a goal in your own words with the skills it needs.
   Profiles can be listed, edited and deleted.
2. **Gap analysis:** the skills you are missing, in the order you would learn
   them, with what each one builds on. A skill counts as known when you know
   one that builds on it.
3. **Learning path:** ordered steps with hours from fixed rules, explained on
   the page, and a finish date at the pace you pick.
4. **Progress:** tick a step done and the next one opens; the path shows how
   far you are.
5. **Agent:** the AI writes a study plan for a step. When the AI fails, you
   still get a plan, built from the skill graph.

Extensions on top:

- Skill search that forgives typos and aliases ("javscript", "k8s").
- Add or remove goals later: the path follows and keeps what is done.
- Your years as a developer change the hours of every step.
- Your own pace (5, 10 or 20 hours a week) with a finish date.
- Each study plan says what you can skip, because you know a similar skill or
  another language.
- An agent that argues with you about the order: want a locked step first?
  Make your case, the AI answers, and you can still open it anyway.
- "20 min a day": one short session each workday, taken from the study plan.
  A missed day adds no work, only the finish date moves.
- One command to run it all with Docker.

The decision log in `.worklog/README.md` explains each choice.

## Layout

- `lib/learning_path/`: the core: skill graph, gap analysis, path, progress, LLM calls
- `lib/learning_path_web/`: the web pages
- `priv/data/skills.json`: the skill graph from the challenge starter kit
- `.worklog/README.md`: decision log
- `CLAUDE.md`, `AGENTS.md`: the rules the coding agent (Claude Code) follows
- `.worklog/sessions/`: the agent's session logs per day, with personal data removed
- `.worklog/agent-memory/`: the notes the agent keeps between sessions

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
limit and catches crashes for any provider. Gemini (`LearningPath.LLM.Gemini`)
is the only one so far; another needs one module with `request/4` and
`name/0`. The pages only ever say "AI", so a new provider changes no text, and
`name/0` only shows in the server log.

When Gemini is busy (503 or 429) the call is retried twice. Without a key, or
when Gemini is slow (over 12 seconds), down, or answers in a shape the app
doesn't accept, you still get a plan, or an answer about the order. It is
built from the skill graph instead, the page says so, and you can ask the AI
again later.

## Tests

```sh
mix test
```
