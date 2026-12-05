# Work log
## About your build

| | |
|---|---|
| Stack you built in | Elixir (Phoenix, Ecto, SQLite) |
| Interface (API, CLI, UI, other) | Server-rendered HTML pages (Phoenix controllers, no LiveView) |
| Coding agent(s) and model(s) | Claude Code, Claude Opus 5.5 |
| LLM used in the agent feature | Gemini (`gemini-3.5-flash-lite` by default, set with `GEMINI_MODEL`), called with Req |
| Extensions built, if any | All in Elixir: 1. skill search that forgives typos and aliases (D9); 2. add or remove gaps, and the path keeps your progress (D18); 3. years as a developer change the hours (D21); 4. your own pace with a finish date (D22); 5. a "you can skip" list in each study plan (D26); 6. an agent that argues about the order of the steps (D27); 7. a 20 minute daily pace that is kind to missed days (D28); 8. one command to run it with Docker (D23) |
## Decisions
### D1. Build in Elixir and Rust together
- **When:** day 1. **Area:** architecture. **Commits:** `cf70aab`
- **Context:** my distance is "far", so I can pick Rust or Elixir. Each is good at a different part of this service. **Options considered:** Elixir only; Rust only; Elixir app with a Rust core called through Rustler; two separate services talking over HTTP.
- **Choice:** one Elixir app with a Rust core called through Rustler (a NIF).
- **Why:** Rust holds the pure logic (skill graph, gap analysis, path order), which is easy to type and test. Elixir holds the parts that can fail, like LLM calls, where supervisors and timeouts give a clean fallback. One app means one command to run it. Trade-off: a crash inside a NIF can take down the VM, so the Rust side stays small and returns `Result`s instead of panicking.
- **Agent's role:** the agent laid out the split and scaffolded both sides. I chose to use both languages.
- **Looking back:** replaced by D3 on day 1. The organizers said the five core capabilities must be in one stack, so this split doesn't fit the rules.
### D2. Server-rendered HTML pages without LiveView
- **When:** day 1. **Area:** interface. **Commits:** `cf70aab`
- **Context:** the five capabilities have to be shown in a 3-minute screen recording. **Options considered:** JSON API with curl; CLI; Phoenix LiveView; plain Phoenix controllers with HEEx templates. **Choice:** plain Phoenix controllers and HEEx templates, SQLite for storage.
- **Why:** pages are easier to follow in a video than curl output. I chose not to use LiveView to keep the request flow simple and close to what I know. SQLite means no database server to install. Trade-off: no live updates without a page reload. **Agent's role:** I couldn't decide on the interface, so the agent proposed this one and I accepted.
- **Looking back:**
### D3. Core in Elixir only, Rust only for extensions
- **When:** day 1. **Area:** architecture. **Commits:** `206c33f`
- **Context:** the kick-off video says "pick one stack", and the organizers then said the five core capabilities must be in one stack from my distance. Anything on top can be in any stack. They later confirmed that using both is fine, but the submission form takes one stack, and it should be the one the core is built in. So the form says Elixir. **Options considered:** keep the Rust core and ask for an exception; move all core logic to Elixir and drop Rust; move core logic to Elixir and use Rust only for an extension.
- **Choice:** all five core capabilities in Elixir. The Rustler crate is removed before any logic was written in it. Rust may return later as a separate extension, for example a small CLI.
- **Why:** it keeps the entry within the rules, and judges score idiomatic code in one stack. Removing the crate now costs almost nothing because it only held a test function. Trade-off: the graph logic is written in Elixir instead of Rust, which is fine for 100 skills.
- **Agent's role:** the agent read the kick-off video slides, flagged the "pick one stack" rule, and paused before writing Rust logic. I got the clarification from the organizers. The agent then removed the crate and Rustler.
- **Looking back:**
### D4. Keep the skill graph in memory, not in the database
- **When:** day 1. **Area:** data. **Commits:** `f061537`
- **Context:** every gap analysis reads the 100-skill graph from the starter kit. The graph never changes while the app runs. **Options considered:** seed it into a database table and query it; load it into a GenServer or Agent; load it once at boot into `:persistent_term`. **Choice:** load and validate `priv/data/skills.json` at boot and store it in `:persistent_term`. Profiles will store skill ids that point into it.
- **Why:** reads are free and need no process, so there's no bottleneck and nothing to crash. Validation at boot (no duplicate ids, no missing parents, no cycles) means a broken file stops the app at start instead of giving wrong paths later. Trade-off: changing the graph needs a restart, and the database can't join on skill names. **Agent's role:** the agent proposed the three options and wrote the loader and its tests. I accepted the in-memory choice.
- **Looking back:**
### D5. Gap analysis rules: parents first, known parents implied, hints from what you know
- **When:** day 1. **Area:** domain logic. **Commits:** `41ab93d`
- **Context:** the skill graph only has names and parents. The gap list needs a sensible order and should say what makes a step easier. **Options considered:** a flat list of goal skills minus known skills; adding missing parents and ordering parents first; a full weighted graph search.
- **Choice:** for each goal, walk from the root down and add every skill not known yet, once, parents first. Knowing a skill counts as knowing its parents (MySQL means SQL). Each gap records why it's there (goal, or needed first for X) and what it builds on: a known sibling (PostgreSQL after MySQL), or else a known parent.
- **Why:** it matches how people learn and is easy to explain on screen. The "builds on" hint is what the learning path will use to shorten time estimates and show what can be skipped. A weighted search would be overkill for a graph at most 3 levels deep.
- **Agent's role:** the agent wrote the rules and tests. Running a real example showed SQL listed as missing for someone who knows MySQL, so we added the implied-parents rule and made a sibling hint win over a parent hint.
- **Looking back:** on day 1 the gaps page showed "Node.js: similar to Vue.js". A parent you ticked now beats a sibling (D12).
### D6. Project CLAUDE.md as the agent's rulebook, sessions run from the repo
- **When:** day 1. **Area:** agent setup. **Commits:** `7708b2b`
- **Context:** the rules (Elixir-only core, work log trailers, no secrets) kept coming up in conversation, and the first session was started from another project folder, so its log mixes in unrelated context. **Options considered:** repeat the rules in each prompt; rely on the Phoenix-generated `AGENTS.md` alone; add a project `CLAUDE.md` that imports `AGENTS.md` and adds the hackathon rules. **Choice:** a project `CLAUDE.md` that imports `AGENTS.md`. From day 2 every session starts inside this repo so its logs hold only this project. The day 1 log gets exported with unrelated context and personal details removed.
- **Why:** rules in a file apply to every session and can be reviewed in git. Trade-off: the file has to be kept in sync when a decision changes a rule. **Agent's role:** the agent noticed the first session's log was stored under another project and proposed the file. I asked for it to be added.
- **Looking back:**
### D7. A profile stores skill ids as lists, checked against the graph
- **When:** day 1. **Area:** data. **Commits:** `3e5939e`
- **Context:** a profile needs the skills a developer knows and the goal skills they want. The skills themselves live in memory, not in the database (D4). **Options considered:** a join table with one row per profile and skill; two list columns on the profile; free text names matched later. **Choice:** two list columns, `known_skill_ids` and `goal_skill_ids`, stored as JSON arrays in SQLite. The changeset drops duplicates, needs at least one goal, and rejects ids that are not in the graph.
- **Why:** there is no skills table to join with, and gap analysis takes plain lists of ids, so lists need no conversion. Picking skills from the graph keeps ids valid. Trade-off: SQL can't easily ask "who knows MySQL", which this app doesn't need. **Agent's role:** the agent proposed the list columns and wrote the schema, form and tests. Testing showed an empty goal list was accepted, because `validate_length` skips fields that did not change, so the goal check now reads the final value.
- **Looking back:**
### D8. Skill cards with logos and search, logos stored in the repo
- **When:** day 1. **Area:** interface. **Commits:** `34b00a7`
- **Context:** the first form was a dense list of 100 plain checkboxes, which was hard to scan. I asked for an icon per skill, a search, and more space. **Options considered:** brand icons from Simple Icons; logos from Devicon; letter badges with no icon set. For loading: a CDN, a build-time dependency, or SVG files stored in `priv/static`. **Choice:** Devicon logos for 72 skills, stored as SVG files in `priv/static/images/skills/` with the MIT license next to them. The other 28 skills are ideas without a logo (Agile, RAG, QA), so they get a hero icon. Cards show the logo, the name and what the skill builds on. A small script in `assets/js/skill_picker.js` filters the cards and counts the selected ones.
- **Why:** Devicon is made for developer tools and has logos for skills this graph uses a lot, like Java, Azure and AWS. The rules allow no outside scripts or links in the layout, and stored files need no build step. The cards stay plain checkboxes, so the form works without JavaScript. Trade-off: the mapping from skill name to logo is kept by hand, so a test checks that every skill has an icon and every file exists. **Agent's role:** the agent compared the icon sets, wrote the mapping, the cards and the script, and checked them in a real browser. I picked the direction.
- **Looking back:**
### D9. Skill search forgives spelling, versions, aliases and typos
- **When:** day 1. **Area:** interface. **Commits:** `0896ec7`
- **Context:** people write the same skill in many ways: Vue.js, vue, Vuejs, Vue3. A plain text match missed most of them. **Options considered:** a fuzzy search library; matching on the server; a small scoring function in the browser plus a hand-kept alias list. **Choice:** the browser drops case, punctuation, spaces and a version number at the end, then scores each card: exact, start of a word, inside a word, or a small typo. A match on the skill beats a match on what it builds on, and better matches are shown first. One or two letters only match the start of a name. Aliases like `k8s` and `postgres` live in `LearningPathWeb.SkillSearch`, with a test that each one names a real skill.
- **Why:** 100 skills is small enough to score on every key press, so a library or a round trip adds nothing. Aliases cover what no spelling rule can guess. Trade-off: the alias list is kept by hand. **Agent's role:** the agent wrote the rules and tried 25 spellings in a real browser. That showed `s3` also finding "MS 365", which led to the short-word rule.
- **Looking back:**
### D10. A goal skill can't be a skill you already know
- **When:** day 1. **Area:** domain logic. **Commits:** `8c5abd4`
- **Context:** the form let you tick the same skill as known and as a goal, which makes no sense and would give an empty step. **Options considered:** allow it and let gap analysis mark it as covered; hide known skills in the goal list only; hide them and also refuse it on the server. **Choice:** hide them and refuse it on the server. Ticking a known skill hides and unticks it in the goal list. The changeset refuses a goal that is also in the known list, so the rule holds without JavaScript. Only skills you ticked count. A parent you know through a child (SQL through MySQL) can still be picked, and gap analysis shows it as covered.
- **Why:** the screen stops the mistake early, and the server is the one place the rule can't be skipped. Hiding implied parents too would surprise people, since they never ticked SQL. **Agent's role:** I spotted the problem while using the form. The agent wrote the rule, the script and the tests, and checked it in a real browser.
- **Looking back:**
### D11. A transit map look, and notifications that close on their own
- **When:** day 1. **Area:** interface. **Commits:** `2a64f20`
- **Context:** the pages still used the Phoenix starter theme, and the profile page was a plain list. Notifications stayed until clicked, and their close button needs LiveView, which this app doesn't use. **Options considered:** keep the starter theme and adjust colours; a generic dashboard look; a look taken from the product itself.
- **Choice:** a transit map. Skills are stations on a line: grey for what you know, a yellow "you are here", green rings for goals and a bigger ring for the last one. One green, navy text, white background, and Overpass (a signage typeface) stored in `priv/static/fonts` with its OFL license. The profile and home pages draw that line. Notifications get a timer bar: they close after 4 seconds (7 for errors), hovering pauses them, and the x closes them at once.
- **Why:** a learning path is a route, so the picture explains the product without words, and the path page can add stops to the same line. The timer bar's CSS animation drives the close, so pausing on hover needs no extra code.
- **Agent's role:** I asked for a better theme and a timer. The agent proposed the transit idea, built it, and checked light mode, dark mode and the timer in a real browser.
- **Looking back:** grey for done steps fought the progress bar, which fills green as you finish, so the colours were swapped: green is what you have (known skills, done steps), grey what is left. The transit look stays.
### D12. Gap analysis shown as stops on the profile line
- **When:** day 1. **Area:** domain logic, interface. **Commits:** `3e3ebef`
- **Context:** gap analysis worked but no page showed it. It also needs to stay apart from the learning path, which adds time estimates and progress. **Options considered:** a separate gaps page with a table; gaps grouped by goal; the missing skills as stops on the profile line.
- **Choice:** `Profiles.analyze_gaps/1` runs the analysis for a saved profile and skips ids no longer in the graph. The profile page draws each missing skill as a stop after "you are here", parents first, with why it is needed and what it builds on. Goals covered through a known child show as covered. A "builds on" hint now prefers a parent you ticked, then a known sibling, then a parent known through a child.
- **Why:** the line reads in the same order you would learn, and the path page can add estimates and progress to the same stops. The hint change came from seeing "Node.js: similar to Vue.js" on the page: under JavaScript, siblings are different tools, while under SQL they are alike.
- **Agent's role:** the agent wrote the context function, the page and the tests, spotted the wrong hint in a browser screenshot, and proposed the new order.
- **Looking back:**
### D13. Gaps drawn as a branching line, drawn in on load
- **When:** day 1. **Area:** interface. **Commits:** `0138de5`
- **Context:** the flat list didn't show which skill unlocks which. I asked for a hierarchy and some motion on the line. **Options considered:** indent only; nested lists; a tree flattened into rows with the connectors worked out on the server.
- **Choice:** `GapAnalysis.tree/1` puts each gap under the missing skill it builds on, in learning order. The view turns the tree into rows with metro-style branches, names every skill a step unlocks, and marks the first step "Start here". Rows draw in from the top on load, with no motion for people who turn it off.
- **Why:** rows keep the lines exact at any depth with plain CSS and no client code. The tree is core logic, so it lives in Elixir with tests.
- **Agent's role:** the agent wrote the tree, the rows and the animation, checked them on desktop and phone, and named all unlocked skills after seeing "Needed first for Express.js" on a step that Next.js needs too.
- **Looking back:** the first version clipped each row on its own, which left gaps in the line and cut the tops of names. One mask over the whole line fixed both.
### D14. A learning path is a saved snapshot of the gaps, with rule-based hours
- **When:** day 1. **Area:** domain logic, data. **Commits:** `c8ffa08`
- **Context:** the path has to give an order and a size for each step, and tomorrow's progress check needs a list that stays put. **Options considered:** work the path out on every page view; save it as rows; ask the LLM for estimates.
- **Choice:** `Paths.create_path/1` reads the gap tree top to bottom and saves one `paths` row and its `path_steps` (position, skill, depth, goal, hours, builds on). One path per profile. Hours come from `Paths.Estimate`: 40 for a top-level skill, 25 one level down, 15 deeper, halved for a similar known skill, minus a quarter for a known parent. The page shows the total and the weeks at 10 hours a week, and explains the rule.
- **Why:** a saved list lets progress be ticked off without the order changing. A plain rule is quick, testable and easy to explain, and the LLM feature can add detail later with this as its fallback. The profile and path pages share `LineComponents`, so both draw the same line.
- **Agent's role:** the agent proposed the snapshot and the rule, wrote the context, pages and tests, and checked the flow in a browser.
- **Looking back:**
### D15. Progress is ticked step by step, in learning order
- **When:** day 1. **Area:** domain logic, interface. **Commits:** `438126f`, `6f8d5d1`
- **Context:** the progress check needs a clear next step, and a reload after each tick must not lose your place on the page. **Options considered:** tick any step in any order; tick only open steps, undo anything with a cascade; tick only open steps, undo from the bottom of a branch up.
- **Choice:** each step stores `completed_at`. A step opens once the step it builds on is done, and Undo shows only where nothing after it is done. Progress is counted in hours. Done steps turn grey, the yellow marker moves to the next step, and each piece of line takes the colour of the stop it leads to. A small script keeps the scroll position over the reload and glides to the next step.
- **Why:** the order is the point of a path, so the rules keep it. No cascade means one click never wipes several steps. Hours show real progress better than step counts.
- **Agent's role:** the agent wrote the rules, pages and tests. While I tested it, I found that undo on an early step failed with only an error, the line colours didn't match, grey stops were see-through, and the page jumped after a tick. The agent traced each and fixed it.
- **Looking back:**
### D16. The agent feature writes a study plan per step, with a graph fallback
- **When:** day 1. **Area:** agent feature, reliability. **Commits:** `4823f1f`, `bc1d727`
- **Context:** the brief asks for an LLM feature, and judges test what happens when the call fails. The rest of the app must not depend on it. **Options considered:** let Gemini build the whole path; let Gemini only add text to the gaps page; a study plan per step, asked for with a button.
- **Choice:** a "Get a study plan" button on each step. Gemini gets the skill, what it builds on, the skills you know and what comes next (never your name), and must answer in a fixed JSON shape that is checked field by field. The call runs under a `Task.Supervisor` and is cut off after 12 seconds; busy answers (503, 429) get two quick retries inside that time. On no key, timeout, error status, broken or wrong-shaped JSON, or a crash, the plan is built from the skill graph instead, the page says so, and you can ask again. Plans are saved on the step.
- **Why:** the path and its order stay rule-based and testable, so Gemini adds detail but can't break anything. A button means one call when you want it, not one per page view. Every failure has a test with a stubbed Gemini (`Req.Test`), so no test calls the network.
- **Agent's role:** the agent proposed the feature and the failure list, wrote the client, fallback, pages and 20 tests, and checked the busy state and both themes in a browser. It found Req was missing from the deps and that the line redrew after a plan.
- **Looking back:** the first real call showed `gemini-2.5-flash` was retired and Google often answers 503 when busy, so the default moved to `gemini-3.5-flash-lite` and busy answers are retried. The feature was easy to miss and its effect was not visible, so the path page now points to it, and each Gemini plan has a "Without AI" switch that shows the plan from the skill graph for the same step.
### D17. Levels and years per skill, and a goal in your own words
- **When:** day 1. **Area:** data, domain logic. **Commits:** `f215964`
- **Context:** the brief asks the profile to store skills, levels, experience and a goal (a role, a project or a new stack). We only stored skill ids and goal skills. I spotted this when I read the brief again. **Options considered:** a `profile_skills` table with a row per skill; a JSON map of levels; an `embeds_many` of levels on the profile.
- **Choice:** `embeds_many :skill_levels` (skill, level, years) next to `known_skill_ids`, plus `experience_years`, `goal_kind` (role, project or stack) and `goal_description`. The form shows a level row for each ticked skill. The level of the skill a step builds on changes its hours, and the Gemini prompt gets levels, experience and the goal.
- **Why:** levels only matter with their profile, so an embed keeps them in one row, checked by one changeset, with no joins. Keeping `known_skill_ids` meant gap analysis did not change. Levels in the estimate make them do something, not just get stored.
- **Agent's role:** I asked if the brief was met. The agent checked every row of the brief against the app, found two more gaps (adding or removing gaps, path changes), and wrote the schema, form, tests and a shared profile fixture.
- **Looking back:**
### D18. Gaps can be added or removed, and the path follows without losing progress
- **When:** day 1. **Area:** domain logic, interface. **Commits:** `408095e`, `a8e7bb6`
- **Context:** the brief asks that skills can be added to or removed from the gaps, and that the progress check says what happens if the path changes. The path was a fixed snapshot and profiles could not be edited. **Options considered:** freeze the path and ignore later changes; build a new path and lose progress; rebuild the path and carry over each step's done state and study plan by skill.
- **Choice:** adding a skill makes it a goal, with its missing parents. Removing a goal drops it; removing a skill needed on the way moves it to your known skills, since the goals still need it. Edit profile and every gap change rebuild the path in one transaction, keep done steps and plans by skill, and save what changed on the path. The path page shows it. A Profiles page lists every stored user.
- **Why:** a step is identified by its skill, so carrying over by skill keeps progress through any change. "I know this already" is the honest meaning of removing a needed skill, and the graph stays consistent.
- **Agent's role:** I pointed at the brief's lines on adding, removing and path changes. The agent wrote the rebuild, the gap rules, the pages and 21 tests, and caught a crash when a cleared field was trimmed, plus the line redrawing after a gap change.
- **Looking back:** one change was not enough to show "what happens if the path changes": the box now says when "Up next" moved, and the path keeps its last 5 changes (`changes` replaced `last_change`).
### D19. LLM calls behind a behaviour, with Gemini as the one provider
- **When:** day 1. **Area:** architecture, agent feature. **Commits:** `27e66cb`
- **Context:** I asked if the app works with AIs other than Gemini. It did not: the study plan code called the Gemini client directly, and the time limit lived inside that client. **Options considered:** keep one Gemini module; add Claude and OpenAI clients now; a `LearningPath.LLM` behaviour with Gemini as its only provider.
- **Choice:** `LearningPath.LLM` does the key check, the 12 second limit under the `Task.Supervisor`, crash handling and logging, the same for every provider. A provider implements `request/4` and `name/0`. `LearningPath.LLM.Gemini` keeps only the HTTP call, retries and decoding, and pages name the provider through `LLM.name/0`. The same commit moves copied skill lookups and name joining into `LearningPath.Skills`.
- **Why:** the failure rules the judges test are written once, so a new provider can't skip them. Adding one is a module and a config line. I did not add a second provider: the brief needs one LLM, and each provider needs its own failure tests.
- **Agent's role:** the agent showed what was tied to Gemini, proposed the behaviour, and wrote it with tests that use a fake provider. It also found the copied helpers.
- **Looking back:**
### D20. Friendly error pages, and an expired form goes back instead of crashing
- **When:** day 1. **Area:** interface, security. **Commits:** `81c9b02`
- **Context:** a form sent after a server restart showed Phoenix's `InvalidCSRFTokenError` page. In dev the session secret is new on every start, so this happens often. The 404 and 500 pages were plain text. **Options considered:** keep the error page; turn off the CSRF check; catch the error, change nothing, and go back to the form's page with a message.
- **Choice:** the browser pipeline rescues `InvalidCSRFTokenError`, says "This page had expired, so nothing was changed" and goes back to the page in the Referer, only if it is on this site, else to `/`. 404 and 500 get pages in the app's style, and dev shows them too (`debug_errors: false`); the full error still prints in the console.
- **Why:** the CSRF check stays on, so nothing is saved without a valid token, and the user only clicks again on a fresh page. Checking the host keeps the redirect from sending people to another site.
- **Agent's role:** I reported the crash page. The agent found the cause, wrote the rescue, the pages and 5 tests, and checked a stale form, the retry and both themes in a browser.
- **Looking back:**
### D21. Years as a developer change the hours of every step
- **When:** day 1. **Area:** domain logic. **Commits:** `0c1bcfc`
- **Context:** the profile stored years of experience, but only Gemini used them, so a junior and a senior got the same hours. I asked if experience should change the hours. **Options considered:** leave hours to the skill level alone; use the years per skill; one factor from years as a developer on every step.
- **Choice:** a factor from years as a developer: 0 to 1 years x 1.2, 2 to 4 x 1.0, 5 to 9 x 0.9, 10 or more x 0.8, on top of the factor from the skill a step builds on. No years given changes nothing. The note under the path says what the factor did, and editing the years rebuilds the hours.
- **Why:** experience speeds up learning any new skill, even one unrelated to what you know, which the level factor can't see. The steps are small and capped, so the estimate stays rough and believable. Years per skill stay for Gemini, as levels already cover how well you know a skill.
- **Agent's role:** the agent showed that years did nothing outside Gemini, proposed the table, and wrote it with tests through the whole path.
- **Looking back:**
### D22. Your own pace with a finish date, and an end to the path
- **When:** day 1. **Area:** domain logic, interface. **Commits:** `bf3309f`
- **Context:** the path page turned hours into weeks at a fixed 10 hours a week, and a finished path only said "Path complete". "What comes next" was a step, never a date. **Options considered:** keep 10 hours; a free number of hours; a few set paces saved on the path.
- **Choice:** 5, 10 or 20 hours a week, picked with three buttons and saved on the path (`hours_per_week`, default 10). The page shows the finish date and weeks left. A finished path shows the skills learned, the days from building the path to the last tick, the hours, and the goal it covers, with a link to add more skills.
- **Why:** three paces cover a side project, a steady habit and full focus, and are easy to show in a video. A set list is easy to check and test. The pace belongs to the path, as a new path may come at a different time in your life.
- **Agent's role:** I asked what else the page needs. The agent proposed this with an LLM readiness check and a finish moment, advised against course links Gemini might invent, and wrote it with 5 tests.
- **Looking back:**
### D23. One command to run it anywhere: Docker and run.sh
- **When:** day 1. **Area:** delivery. **Commits:** `13d5d0d`
- **Context:** running the app needed Elixir and Erlang at the right versions, internet for packages and asset tools, and sometimes a C compiler for SQLite. A judge without Elixir, or on Windows, would be stuck before seeing a page. **Options considered:** better setup notes only; a Docker image with a script; a hosted demo.
- **Choice:** the standard Phoenix release Dockerfile, adapted for SQLite: the database and a session secret made on the first start live in a volume, so data survives restarts and nobody has to make a secret. `./run.sh` checks Docker, builds, and serves on localhost:4000, passing `GEMINI_API_KEY` by name only, so without it the app runs on fallback plans. `.tool-versions` pins Elixir and Erlang for running without Docker.
- **Why:** Docker is the one thing most judges already have. A release image runs the app as it would run for real, with migrations at start. A hosted demo would need a server and a Gemini key on it, and could be down on judging day.
- **Agent's role:** I asked if it would run on a new system. The agent listed what a new machine needs, built the image, and drove a whole profile, path, tick and plan in a fresh container.
- **Looking back:**
### D24. Draw level rows only for the skills you pick
- **When:** day 1. **Area:** performance. **Commits:** `6f9a874`
- **Context:** I asked to improve performance. The agent measured first: pages render in 1 to 6 ms with 3 queries and no N+1, assets are compressed and cached, and a study plan waits 1 to 5 seconds on Gemini. The new profile form drew a hidden level row for all 100 skills (3,156 elements), and every save sent 100 levels the server then dropped. **Options considered:** keep the hidden rows; draw rows only for picked skills, with a template row the page copies; turn down Gemini's thinking to speed up plans.
- **Choice:** rows only for skills already picked, plus one `<template>` row that `skill_picker.js` copies with the skill's id, name and logo when you tick a skill, and removes when you untick it.
- **Why:** the form drops to 1,657 elements and a save sends only the levels you set. Without JavaScript the rows of ticked skills still show. Gemini's thinking setting was timed on 6 real plans at three levels and made no difference: the slow plans were Gemini busy (503) or rate limited (429), so that change was left out.
- **Agent's role:** the agent measured each layer, found the hidden rows, timed the Gemini option before rejecting it, and checked the new rows in a browser, including what the form sends.
- **Looking back:**
### D25. One study plan per step: the AI plan when it answers, the graph plan when it doesn't
- **When:** day 2. **Area:** agent feature, interface. **Commits:** `c5b6d76`
- **Choice:** I asked to drop the "With Gemini / Without AI" switch on Gemini plans (see D16). A step shows Gemini's plan when Gemini answered, and the plan from the skill graph when it didn't, with the note and the "Ask Gemini again" button as before. The page hint now says you still get a plan when Gemini can't answer.
- **Why:** one plan per step is simpler to read, and the fallback is still visible exactly when it matters. The page no longer builds a graph plan for every Gemini plan on each view, and a CSS rule and a function go away.
- **Looking back:**
### D26. Each study plan says what you can skip, from a similar skill or another language
- **When:** day 2. **Area:** agent feature. **Commits:** `6e13c38`
- **Context:** I noticed the app never said what to skip because you know it from another language. Known skills only cut the hours, and Gemini was asked to "point out what carries over" with no place in the plan to put it. Most languages are top-level in the graph (PHP, JavaScript, Python), so the graph never links them. **Options considered:** a separate "what to skip" page; cut hours for any known language; a "You can skip" list in each study plan.
- **Choice:** plans get a `skip` list of up to four items, shown above "Focus on". Gemini is told the skill the step builds on and the other languages you know, and must name where each item comes from. Without AI, the fallback writes it from the same facts: a similar skill ("the ideas PostgreSQL shares with MySQL"), a parent ("any intro to JavaScript"), or another language ("variables, loops, functions..."). Ten languages are named in `Skills`, since the graph has no kinds. Old plans without the list still show.
- **Why:** the plan is where you decide what to study, so the skip list belongs there, and it works with or without Gemini. Hours stay as they are: what a language saves is a guess, and the estimate rules are tested and explained on the page.
- **Agent's role:** the agent found that languages are not linked in the graph, wrote the prompt, check, fallback, page and 8 tests, and checked real Gemini and fallback plans in a browser.
- **Looking back:**
### D27. An agent that argues with you about the order of the steps
- **When:** day 2. **Area:** agent feature, domain logic. **Commits:** `b24d75c`
- **Context:** a locked step waits for the step it builds on, and the page never said why or let you disagree. I asked for the brief's idea of an agent that argues about the order. **Options considered:** let Gemini reorder the path; unlock any step with no questions; argue first, then let you open the step early.
- **Choice:** a locked step has "Want to do this first?": you say why, and Gemini answers with a verdict (agree or wait), a reply and up to three points, saved on the step. It is told to keep the order unless your reason shows you know what the earlier step teaches. Only after an answer can you open the step early (`opened_early_at`); it can then be done before the step above it. Without AI, the reply comes from the graph and never agrees. Answer checks moved to `LLM.Answer` for both features.
- **Why:** the path stays rule-based and the final call stays yours, so Gemini can't break the order, only argue about it. The first prompt agreed even with "Node.js looks boring", so it was made to push back on reasons like that.
- **Agent's role:** the agent designed the flow, wrote the module, routes, page and 18 tests, and tried weak and strong reasons against real Gemini, which led to the stricter prompt.
- **Looking back:**
### D28. A daily pace: 20 minutes each workday, kind to missed days
- **When:** day 2. **Area:** domain logic, interface. **Commits:** `4d8045d`
- **Context:** I asked for the brief's idea of a path that fits into the 20 minutes before standup and still works after a missed day. Paces were 5, 10 or 20 hours a week, and a step (25 hours for Node.js) was the smallest unit. **Options considered:** a smaller weekly pace; daily sessions with streaks and catch-up; daily sessions where a missed day only moves the finish date.
- **Choice:** a "20 min a day" pace. The path page shows "Today's 20 minutes": the next step, session 4 of 75, and the focus point of its study plan for that session. "Done for today" counts it on the step (`sessions_done`), and the last session marks the step done. Sessions are on workdays, so the finish date skips weekends. After a gap the page says how many workdays were missed and how far the finish date moved, and the next session is just the next one. The maths is in `Paths.Daily`.
- **Why:** 20 minutes only works if the app says what to do in them, so the session comes from the plan you already have, with or without Gemini. Streaks and catch-up punish the missed day the brief asks about, so there are none. Session time counts in the progress bar, so it moves every day.
- **Agent's role:** the agent designed the sessions, wrote the date maths, pages and 13 tests, and checked missed days on the running app. A second session found that rebuilding a path gave new steps no `sessions_done`, which broke 7 tests, and fixed it.
- **Looking back:**
### D29. Pages say "AI", not the name of the provider
- **When:** day 2. **Area:** agent feature, interface. **Commits:** `67c0286`
- **Context:** the pages said "written by Gemini" and "Gemini says wait". I asked what happens if we change Gemini to OpenAI. The labels already came from the provider's `name/0`, but plans and debates were saved with the source `"gemini"`, so an OpenAI answer would have been saved as a Gemini one. **Options considered:** keep showing the provider's name; a generic word on the pages. **Choice:** pages and messages say "AI" ("written by AI", "The AI says wait"). The saved source is `"ai"`, and a migration renames the old rows. `name/0` stays on the provider, for the server log only. The README and this log still say Gemini is the provider.
- **Why:** a new provider then needs one module and no copy or data changes, and the page reads the same whichever model answers. Trade-off: the page no longer says which model wrote a plan. **Agent's role:** the agent found the provider name was already pluggable but the saved source was not, and asked me which wording to use. It made the change, the migration and a test that the page never names the provider.
- **Looking back:**
## Anything else
