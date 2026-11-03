# Agent kit changelog

The kit version describes the **docs structure** a project uses. Skill behavior changes apply to every project immediately (the skills are shared) and are listed here only for reference. Structure changes need a one-time upgrade in each project: run `/adopt-project` and say "upgrade the kit docs". It reads the stamp in the project's `AGENTS.md` ("Docs structure: agent-kit X.Y"), applies every **Migration** below that is newer, and bumps the stamp.

Current version: **1.7**

## Unreleased (branch marco/main)

Structure: none.

Skill behavior: `kit.mjs install --tools codex` copies the skills into `.agents/skills/`, the folder Codex CLI reads in a repo (Cursor reads it too, next to `.claude/skills/`, so a repo with both copies shows each skill twice in Cursor). `project-docs` notes that Codex CLI reads `AGENTS.md`, including nested ones, natively. Tried on a real project: a monorepo installed with `--tools claude,codex`.

## 1.7 (2026-10-14)

Theme: telling people what changed.

Structure:
- Optional `docs/comms/<date>-<slug>/` in a project: output meant for people (text, a PDF, slides, images) with a `comms.md` (template `comms`) that records the audience, scope, language, the sources of every claim, the message, the outputs and what was left out. A record like `changes/`; `check-docs` doesn't scan it, and a project that never makes such output has nothing to add.
- `project-docs/SKILL.md` gains "Telling people": seven rules the new skills share (facts only from reports, the milestone report, the changelog and living docs; translate internals; the audience's language; the look from `design-system.md`; the owner approves and publishes; rendering; where it goes).
- New script `project-docs/scripts/render.mjs`: HTML to PDF or PNG with the Chrome, Edge or Chromium already installed (headless, temporary profile, Node built-ins only).

Migration from 1.6 (on a branch):
1. Nothing in the docs has to change: no template gained a required section.
2. Bump the stamp and the living docs' markers to 1.7.
3. Team repo: `kit.mjs install <repo>` again; the four new skills are not in the core set (add them with `--set`).
4. Write `changes/<today>-kit-upgrade-1.7/report.md` and run `check-docs`.
Finished specs and reports are history and are not rewritten.

Skill behavior: new `/announce` (release notes, a post or a team message for an audience and a scope; key points with sources shown to the owner first), `/one-pager` (a one-page A4 PDF; a Docs artifact on request in Claude Code), `/deck` (slides: the Slides artifact in Claude Code with PPTX and PDF downloads, else `deck.html` and a PDF), `/visual` (post cards, covers, charts and diagrams, including Mermaid from the docs, as PNG; a Design canvas on request). None of them posts, sends or shares anything. The guide gained a "What's new" section, and the release steps a line to write each release's entry.

## 1.6 (2026-10-13)

Theme: design, and always knowing what to run next.

Structure:
- UI projects get a design doc pair: `docs/agent/design-system.md` (how the product looks: source, brand and voice, tokens, layout, components and states, imagery, do and don't, assets; template `design-system`) and a reshaped `docs/agent/design.md` (how the project designs: the design system pointer, screens and flows, states, accessibility, UI language, mockups). Visual files (brand book, mockups, assets) live in `docs/design/`. `check-docs` requires "Source", "Tokens" and "Components" in a 1.6 design-system doc and "Design system" and "Mockups" in a 1.6 design doc.
- When the source of the look is a Claude Design system or another repo, `design-system.md` is an export with "synced on <date>" and is edited at the source, then `/design sync`.
- Specs carry a `Mockups:` line in Design for changes that add or reshape screens; plans carry a Mockups preference. Older specs and plans stay valid.
- Milestone report: `changes/<date>-plan-<milestone>/report.md` (template `plan-report`), written by `/autopilot` next to the plan and updated at every checkpoint: the tour of what was built (how it fits together, data, decisions, new terms), the status of every change, and what wasn't verified. The plan's header links it. `check-docs` requires "How it fits together now" and "Status" in it.
- Optional: `.agent-kit.json` may record `hooks` (scope, tools, settings files, extra deploy patterns) when a repo turns the hooks on.

Migration from 1.5 (on a branch):
1. UI project: split `design.md`. Move Identity, Layout, Components, Iconography and imagery, Motion (into Tokens) and Not generic (as "Do and don't") into a new `design-system.md` from the template, keeping every sentence (check that every line of the old doc is in the new pair); fill its Source ("This file", pointing at the tokens file in code, unless the look lives in a Claude Design system or another repo: then run `/design reuse`). Reshape `design.md` to the template: the design system pointer, Screens and flows, States, Accessibility, UI language, Mockups (written from how the project already works: a project that designs screens in Claude Design first says so); sections the template doesn't name stay as their own sections. Move any brand book, mockups or exported assets into `docs/design/`. Add both docs to the `AGENTS.md` map.
2. Non-UI project: nothing to change.
   Plans: nothing to change; milestone reports appear for plans built from now on (an existing finished plan may get one written from its change reports, if the owner wants the tour kept).
3. Bump the stamp and the living docs' markers to 1.6.
4. Team repo: `kit.mjs install <repo>` again (the core set now includes `next`; add `design` or `brainstorm` with `--set`). Hooks are opt-in: `kit.mjs hooks <repo>` (`--scope project` for the team).
5. Write `changes/<today>-kit-upgrade-1.6/report.md` and run `check-docs`.
Finished specs and reports are history and are not rewritten.

Skill behavior: new `/design` (reuse, create, sync, check, mockup; Claude Design where the tool has it, else `design-system.md`, a tokens proposal and an HTML brand book), `/brainstorm` (many ideas from the product's own docs, narrowed to 3–5 with evidence) and `/next` (which command to run next, and why). `/feature-spec` and `/plan` ask whether a UI change gets a mockup; `/autopilot` doesn't build a UI change whose required mockup isn't approved, and keeps its milestone tour as the plan's report. `/new-project` asks one design question and hands the look to `/design`; `/adopt-project` builds `design-system.md` from the design facts in the code. New `kit.mjs next` (read-only state and suggestions) and `kit.mjs hooks` (opt-in hooks: a short state at session start, `check-docs` errors at the end of a turn that changed the docs, a one-time reminder about missing reports or a stale note, a question before pushing to the main branch or deploying; Cursor gets the end-of-turn hook only). `check-docs`'s checks moved into `check-docs-core.mjs` with identical output.

## 1.5 (2026-10-13)

Theme: the kit knows its own files, travels with the team, and catches the overview docs drifting.

Structure:
- Template markers: every doc made from a template carries `<!-- agent-kit X.Y: template <name> -->` under its title, so upgrades and `check-docs` know which template and version it follows. Kit files carry the same kind of marker (`skill`, `script`).
- Reports: "Docs updated" is a table with a row per living doc (feature, product, architecture, glossary, integrations, critical, ADR, roadmap/state), each answered "updated" or "not needed: why". `check-docs` requires the section in reports written with 1.5.
- Optional, for teams: the kit's skills copied into the repo (`.claude/skills/`, read by Claude Code and Cursor; `.agent/skills/` for Antigravity) with `.agent-kit.json` recording version and file hashes.
- `check-docs.mjs` also checks: the sections each template requires (by marker), living docs whose template version is behind the stamp, feature docs never linked from `product.md` or `architecture.md`, and `product.md` calling something planned that already has a feature doc.

Migration from 1.4 (on a branch):
1. Run `node <kit>/project-docs/scripts/kit.mjs mark-docs <repo>`: living docs get the 1.4 marker, records (`changes/`, `decisions/`) get `legacy`. Check the list it prints; a doc it couldn't place keeps no marker.
2. Bump the stamp to 1.5 and the living docs' markers to 1.5 (no living-doc section changed in 1.5).
3. Run `check-docs.mjs`. Fix every feature doc that `product.md` or `architecture.md` doesn't link, and every "planned" line that names something built: these are the overview docs that drifted.
4. For a team repo, offer `node <kit>/project-docs/scripts/kit.mjs install <repo>` (core set) and commit the copies with `.agent-kit.json`.
5. Write `changes/<today>-kit-upgrade-1.5/report.md` (with the new "Docs updated" table) and run the script again.
Finished specs and reports are history and are not rewritten.

Skill behavior: `/feature-report` fills the "Docs updated" table; `/autopilot` updates the overview docs with every change, gives a change added mid-plan a short spec before code, and raises waiting work at three changes; `/new-project` and `/adopt-project` offer the in-repo install for teams. New `kit.mjs` (install, status, uninstall, mark-docs); `install.ps1 -Uninstall` and `install.sh --uninstall` remove the links. The kit documents itself (`AGENTS.md`, `docs/agent/`, including how to write a skill), and `GUIDE.html` was rebuilt to explain everything.

## 1.4 (2026-10-11)

Theme: docs a person can understand, and docs that can't silently drift.

Structure:
- `docs/agent/glossary.md`: the project's own terms and the technical patterns it relies on.
- `product.md` gains "What it does" (today's capabilities, linked to features) and "How it fits" (one diagram of who and what talks to the project).
- `architecture.md` gains "Data model" (every table or collection, with a diagram) and "Main flows".
- `features/<name>.md` gains "How it works" (narrative, diagram, components, data it owns, states); "Where to look" becomes a reading path.
- Templates for new work: specs open with "In short" and a "Technical decisions" table for the owner, then "Design" (replacing "Approach" and "Changes by area"); reports add "How it works now" (walkthrough) and "Implementation decisions"; plans add "How it will fit together" and the owner's preferences (explanation level, who decides technical choices, review checkpoints).
- Rules: candidate critical areas get the default extra rules until the owner decides; live facts in `CURRENT_STATE.md` only from checks run in the session; repo-relative links only, sibling repos as `repo-name:path`, no personal identifiers, map entries only for paths that exist.
- `scripts/check-docs.mjs`: the mechanical doc gate (machine paths, broken links, missing files, emails, missing tests in the risk map, outdated stamp).

Migration from 1.3 (on a branch, see `/adopt-project` step 1):
1. Run `node <kit>/project-docs/scripts/check-docs.mjs <repo>` and fix its errors.
2. Write `glossary.md` from the terms in the code and docs; ask the owner to correct definitions you had to infer. Add it to the `AGENTS.md` map.
3. Add "What it does" and "How it fits" to `product.md`.
4. Add "Data model" (every table or collection that exists in the code) and "Main flows" to `architecture.md`.
5. Add "How it works" to each `features/<name>.md`, from the code, and turn "Where to look" into a reading path.
6. Check every live fact in `CURRENT_STATE.md` (or mark it unverified); note in `critical.md` that candidates get the default rules until decided.
7. Bump the stamp, write `changes/<today>-kit-upgrade-1.4/report.md`, run the script again and do a docs-check pass on everything written.
Finished specs and reports are history and are not rewritten.

Skill behavior: new `/explain` (walk through how any part works, optionally saved into the living docs). `/plan` adds a technical round and the owner's preferences; `/feature-spec` writes "In short", the decision table and the design with diagrams; `/feature-report` writes the walkthrough and keeps `architecture.md`, `glossary.md` and "How it works" true; `/autopilot` honors review checkpoints and ends with a milestone tour; `/adopt-project` works on a branch, keeps backups in a lasting place, and ends with the script and a docs-check pass; `/docs-check`, `/handoff`, `/new-project` run the script; `/resume` and `/handoff` follow the live-facts rule.

## 1.3 (2026-10-12)

Structure:
- `docs/agent/critical/<area>.md`: an optional deep file per critical area, holding only what has no other home: the path through features and services, failure scenarios, test matrix, review checklist, runbook, incident history. Invariants stay in `features/` and `integrations/` and are linked. `critical.md` stays the short index, with a "Details" link for each area that has a file. Template `templates/docs/critical-area.md`.

Migration from 1.2:
1. For each confirmed area in `critical.md` that spans several features or services, or has a runbook or test matrix worth writing down, propose a `critical/<area>.md` to the owner; write the ones they agree to and add the "Details" link.
2. Every area named in an incident report gets its file.
3. Bump the stamp.

Skill behavior: `/feature-spec` copies the area file's test matrix into its test plan; `/feature-report` checks the matrix still holds; `/pr` uses its runbook and review checklist; `/incident` follows and updates its runbook and history; `/docs-check` verifies its paths and test names.

## 1.2 (2026-10-12)

Structure:
- `changes/<date>-plan-<milestone>/plan.md`: the milestone plan written by `/plan` and executed by `/autopilot` (ordered changes, dependencies, approvals, autopilot permissions, run log). Template `templates/changes/plan.md`.

Migration from 1.1: none needed (the file appears when a plan is made). Bump the stamp.

Skill behavior: new `/plan` and `/autopilot`. The kit works in Claude Code, Cursor and Antigravity: skills refer to each other by relative path, tool-specific wording is neutral, and `install.ps1` / `install.sh` link the skills into each tool. This changelog moved into `project-docs/`.

## 1.1 (2026-10-12)

Structure:
- `docs/agent/integrations/<service>.md`: one living doc per external service (access and secret names, calls, limits, failure behavior, data mapping, testing). Template `templates/docs/integration.md`.
- `docs/agent/critical.md`: the risk map, listing the areas where a mistake is expensive, with blast radius, invariants and extra rules for changes. Template `templates/docs/critical.md`.
- `AGENTS.md` carries a stamp line: `Docs structure: agent-kit 1.1`, and its map links both new docs.

Migration from 1.0:
1. Find every external service the code talks to (HTTP clients, SDK imports, webhook routes, secret names) and create `integrations/<service>.md` for each, asking the owner what code can't show.
2. Propose candidate critical areas from the signals in `project-docs` ("Critical areas"); write `critical.md` with only the entries the owner confirms.
3. Add both docs to the `AGENTS.md` map and add or bump the stamp line.

Skill behavior: `/feature-spec`, `/feature-report`, `/pr`, `/incident` use `critical.md` and `integrations/`; `/resume` notices an outdated stamp; `/adopt-project` has an upgrade mode.

## 1.0 (2026-10-12)

Initial structure: `AGENTS.md` + `CLAUDE.md` (`@AGENTS.md`); `docs/agent/` with `product`, `context`, `architecture`, `conventions`, `testing`, `release`, `design`, `ROADMAP`, `CURRENT_STATE`, `decisions/`, `features/` (now), `changes/<date>-<slug>/` (brief, spec, report, bug, incident).

A project adopted before stamps existed and without `integrations/` or `critical.md` counts as 1.0.
