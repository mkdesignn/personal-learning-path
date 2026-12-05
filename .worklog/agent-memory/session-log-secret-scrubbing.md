---
name: session-log-secret-scrubbing
description: "Before committing session logs, scrub Gemini keys in every format and never print secret context while checking"
metadata:
  node_type: memory
  type: feedback
  originSessionId: 73cf0f23-c2c2-4c85-8258-25161cb23607
  modified: 2026-12-05T14:23:02.540Z
---

Before committing Claude Code session logs to `.worklog/sessions/`, remove Gemini keys in every format: the old `AIza…`, the newer `AQ.…`, short fragments of either, and any value after `GEMINI_API_KEY=` (quoted or not), not only paths, emails and account ids. When checking for leftovers, print counts only, never surrounding text.

**Why:** on 5 Dec 2026 the day 2 export only looked for `AIza…`. A session had started a server with `GEMINI_API_KEY='AQ.…'` inline, so the real key went out in pushed commit 427dd56 of the public repo. It can't be removed from history because history must not be rewritten (see CLAUDE.md), so the user had to revoke the key. A "masked" diff check then printed most of the key into the conversation anyway.

**How to apply:** scrub with broad patterns, then scan with counts only before any `git add` of a log. Also never start a server with a key written inline in a command: it ends up in the logs. Related: [[browser-tests-use-throwaway-profiles]], [[hackathon-schedule]].
