# Work log

## About your build

| | |
|---|---|
| Stack you built in | Elixir (Phoenix, Ecto, SQLite) + Rust (core logic via Rustler) |
| Interface (API, CLI, UI, other) | Server-rendered HTML pages (Phoenix controllers, no LiveView) |
| Coding agent(s) and model(s) | Claude Code, Claude Opus 5.5 |
| LLM used in the agent feature | |
| Extensions built, if any | |

## Decisions

### D1. Build in Elixir and Rust together

- **When:** day 1
- **Area:** architecture
- **Context:** my distance is "far", so I can pick Rust or Elixir. Each is good at a different part of this service.
- **Options considered:** Elixir only; Rust only; Elixir app with a Rust core called through Rustler; two separate services talking over HTTP.
- **Choice:** one Elixir app with a Rust core called through Rustler (a NIF).
- **Why:** Rust holds the pure logic (skill graph, gap analysis, path order), which is easy to type and test. Elixir holds the parts that can fail, like LLM calls, where supervisors and timeouts give a clean fallback. One app means one command to run it. Trade-off: a crash inside a NIF can take down the VM, so the Rust side stays small and returns `Result`s instead of panicking.
- **Agent's role:** the agent laid out the split and scaffolded both sides. I chose to use both languages.
- **Commits:**
- **Looking back:**

---

### D2. Server-rendered HTML pages without LiveView

- **When:** day 1
- **Area:** interface
- **Context:** the five capabilities have to be shown in a 3-minute screen recording.
- **Options considered:** JSON API with curl; CLI; Phoenix LiveView; plain Phoenix controllers with HEEx templates.
- **Choice:** plain Phoenix controllers and HEEx templates, SQLite for storage.
- **Why:** pages are easier to follow in a video than curl output. I chose not to use LiveView to keep the request flow simple and close to what I know. SQLite means no database server to install. Trade-off: no live updates without a page reload.
- **Agent's role:** I couldn't decide on the interface, so the agent proposed this one and I accepted.
- **Commits:**
- **Looking back:**

## Anything else
