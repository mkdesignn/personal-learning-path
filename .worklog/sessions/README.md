# Session logs

The Claude Code session logs for this project, one JSON object per line, as
Claude Code keeps them. Each day has its own folder. The decision log in
`../README.md` explains the choices made in them.

## Day 1 (Fri 4 Dec)

| File | What happened |
|---|---|
| `2026-12-04-1102-c081cf63-day-1-part.jsonl` | The first session. It was started from another project's folder, before the hackathon had its own. Understanding the brief and the kick-off video, the stack choice (D1, D2), switching the core to Elixir only after asking the organizers (D3), the skill graph (D4), gap analysis (D5) and the project `CLAUDE.md` (D6). It starts at the first hackathon message. |
| `2026-12-04-1334-ac30f4ce.jsonl` | A short session started in the repo, which stopped right away. |
| `2026-12-04-1334-b018b5d3-day-1-part.jsonl` | The main day 1 build, in the repo: profiles (D7), skill search and logos (D8, D9), the transit map look (D11 to D13), learning paths, progress and the AI study plan with its fallback (D14 to D16), levels, editing gaps, error pages, pace and Docker (D17 to D24). It is cut at midnight and goes on in the day 2 folder. |

## Day 2 (Sat 5 Dec)

| File | What happened |
|---|---|
| `2026-12-04-1334-b018b5d3-day-2-part.jsonl` | The session that started on day 1, from midnight on: one study plan per step (D25), what to skip in a plan (D26), the agent that argues about the order (D27) and the start of the daily pace (D28). |
| `2026-12-05-0043-59a9538b.jsonl` | The same conversation, which Claude Code also wrote to a new file when its context ran out at 00:43, so the two overlap. It goes on with the daily pace (D28) and stops before its commit, so the next session could take it over. |
| `2026-12-05-1306-36ee3d2e.jsonl` | A one minute session asking about folder access. |
| `2026-12-05-1307-73cf0f23.jsonl` | Finishing D28, the demo videos, "AI" instead of the provider's name (D29), the step buttons side by side (D30) and these logs (D31). It ends where the logs were exported, so the last commit is not in it. |
| `2026-12-04-1102-c081cf63-day-2-part.jsonl` | The first session again, on day 2: looking at a sample log, exporting the day 1 logs, and finding that the day 2 logs still held an API key (see below). |

Times in the file names are local time (CET) when the session started.

## What was removed

- Local paths: the home folder is `~` and the user name is `USER`.
- Email addresses, and the account and organization ids Claude Code stores.
- Screenshots and other base64 data, which also showed local data.
- Copies of the full API requests, which repeat what the log already has.
- For the session started in another project's folder: the context Claude Code
  added from that project (its rules, notes, file list and tool lists), that
  folder's path and project names, and the output of two commands that quoted
  file names from it. The tool calls themselves are still there.

Nothing else was changed.

An API key did end up in two day 2 logs, inside a command that set it for one
run. The first cleaning only knew older key formats, so it missed it. It was
found while exporting day 1 and replaced with `[key removed]` in all files. That
key is being replaced with a new one, so the copy in the git history is useless.
