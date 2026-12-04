# Personal Learning Path

Hackathon entry for "Go beyond your stack": a service that takes a developer's skills and a goal and returns a learning path they can work through step by step.

@AGENTS.md

## Stack rules

- The five core capabilities (skill profile, gap analysis, learning path, progress check, agent feature) are built in **Elixir only**. That's the stack named in the submission.
- Rust may be used only for extensions on top of the core, never for core logic.
- Interface: server-rendered Phoenix controllers and HEEx templates. **No LiveView.**
- Storage: SQLite through Ecto. The skill graph is static and lives in `:persistent_term` (see `LearningPath.Skills`), not in the database.
- LLM: Gemini through `Req`. Every LLM call must have a timeout and a fallback that still gives the user a working answer. Judges test what happens when the call fails.

## Map

- `lib/learning_path/skills/`: skill graph and gap analysis (pure functions, no I/O)
- `lib/learning_path/`: other contexts (profiles, paths, progress, LLM client)
- `lib/learning_path_web/`: controllers and templates
- `priv/data/skills.json`: skill graph from the starter kit, do not edit
- `.worklog/README.md`: decision log

## Work log and commits

- Every real decision gets the next id (`D1`, `D2`, ...) and an entry in `.worklog/README.md`, using the template in that file. Write it in the same commit as the first code that carries it out, not later.
- End every commit that carries out a decision with a trailer line per decision, e.g. `Decision: D6`.
- Fill in the `Commits:` line of earlier decisions as hashes become known.
- Keep the log under 200 lines and set `When:` to the hackathon day (day 1 = Fri 4 Dec).
- Never squash, rebase, amend pushed commits or force-push. The history is part of the submission.
- No AI attribution trailers in commits.

## Before committing

- Run `mix precommit` and fix everything it reports.
- Stage explicit paths, never `git add .`.

## Never commit

- Secrets: API keys go in env vars only (`GEMINI_API_KEY`), never in code, config, tests, logs or the database.
- Local paths, email addresses or account IDs (also in session logs, which get redacted before they're committed).
- Client code or client data of any kind.

## Writing style

Docs, the work log and UI copy use plain, simple English. No em dashes.
