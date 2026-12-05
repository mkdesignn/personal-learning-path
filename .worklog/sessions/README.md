# Session logs

The Claude Code session logs for this project, one JSON object per line, as
Claude Code keeps them. Each day has its own folder. The decision log in
`../README.md` explains the choices made in them.

## Day 2 (Sat 5 Dec)

| File | What happened |
|---|---|
| `2026-12-04-1334-b018b5d3-day-2-part.jsonl` | The session that started on day 1, from midnight on: one study plan per step (D25), what to skip in a plan (D26), the agent that argues about the order (D27) and the start of the daily pace (D28). |
| `2026-12-05-0043-59a9538b.jsonl` | The same conversation, which Claude Code also wrote to a new file when its context ran out at 00:43, so the two overlap. It goes on with the daily pace (D28) and stops before its commit, so the next session could take it over. |
| `2026-12-05-1306-36ee3d2e.jsonl` | A one minute session asking about folder access. |
| `2026-12-05-1307-73cf0f23.jsonl` | Finishing D28, the demo videos, "AI" instead of the provider's name (D29), the step buttons side by side (D30) and these logs (D31). It ends where the logs were exported, so the last commit is not in it. |

Times in the file names are local time (CET) when the session started.

## What was removed

- Local paths: the home folder is `~` and the user name is `USER`.
- Email addresses, and the account and organization ids Claude Code stores.
- Screenshots and other base64 data, which also showed local data.
- Copies of the full API requests, which repeat what the log already has.

Nothing else was changed. API keys were never in the logs: the key is read
from the environment and was never printed.
