---
name: browser-tests-use-throwaway-profiles
description: "Playwright checks against the dev server must create and delete their own profile, never click through the user's profiles"
metadata:
  node_type: memory
  type: feedback
  originSessionId: b018b5d3-f9e6-40f0-b973-fbaf687e68a9
  modified: 2026-12-04T16:31:13.772Z
---

When checking a change in the browser against the running dev server, create a throwaway profile first (with `mix run -e` and `LearningPath.Profiles.create_profile/1`, which needs name, experience_years, goal_kind, goal_description and goal_skill_ids), drive that one, and delete it afterwards with `Profiles.delete_profile/1`.

**Why:** on 4 Dec 2026, scripts that added skills or asked for plans ran against the user's own profiles (8, 23, 24) and silently added goals there. The user had to be told and asked whether to remove them.

**How to apply:** never point a script that posts (add a skill, mark done, ask for a plan, change the pace) at a profile id the user made. Read-only screenshots of their pages are fine. Related: [[hackathon-schedule]], since demo data gets reset before the video.
