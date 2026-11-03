---
name: project-docs
description: The shared conventions and templates for agent-readable project docs (AGENTS.md, docs/agent/, features vs changes, ADRs, testing.md, release.md, CURRENT_STATE). Read this whenever you create, update, or rely on any of those files, or whenever another kit skill (new-project, adopt-project, feature-brief, feature-spec, feature-report, bugfix, incident, docs-check, pr, resume, handoff) points here. Also use it when a user asks where some project knowledge should be written down, or wants to "document", "spec", or "record a decision" in a project that has a docs/agent folder.
---
<!-- agent-kit 1.7: skill project-docs -->

# Project docs: conventions

These docs exist so that any agent, in any tool, on any day, can pick up a project and act correctly without the conversation that produced it. Every rule below serves one of two goals:

1. **An agent can trust what it reads.** A doc that is confidently wrong is worse than no doc, because it gets believed. Most rules here exist to stop docs from drifting away from the code.
2. **An agent reads only what it needs.** Small files with clear jobs, loaded on demand, instead of one large file that eats the context window.
3. **A person can understand the system.** The owner and new developers read these docs too. Rules alone don't explain a design: the docs also say how things work, in plain words and diagrams, and define the project's own terms.

## The structure

```
<repo>/
  AGENTS.md                     the entry point for every tool: mission, rules, commands, map (<70 lines)
  CLAUDE.md                     "@AGENTS.md" plus anything Claude-specific
  .agent-kit.json               (optional) which kit skills are copied into this repo, their version and file hashes
  .claude/skills/<skill>/       (optional) the kit's skills, copied in for the whole team; Cursor reads this folder too
  .agents/skills/<skill>/       (optional) the same copy for Codex CLI (Cursor reads it too)
  .agent/skills/<skill>/        (optional) the same copy for Antigravity
  docs/agent/
    product.md                  what and for whom: pitch, problem, what it does, how it fits, personas, success, non-goals
    glossary.md                 the project's own terms and the technical patterns it relies on
    context.md                  environment, how to run, where it is deployed, house rules
    architecture.md             layers, modules, data model, main flows, security model
    conventions.md              code rules and tooling, each with its reason and its enforcer
    testing.md                  what each kind of change must be tested with, and what makes a test count
    release.md                  branches, CI, deploy, secrets, rollback, board: everything /pr needs
    design-system.md            (UI projects) how the product looks: source, brand, tokens, components, do and don't
    design.md                   (UI projects) how we design: screens, states, accessibility, UI language, mockups
    critical.md                 the risk map: areas where a mistake is expensive, and their extra rules
    critical/<area>.md          optional deep file per area: path, scenarios, test matrix, checklist, runbook, incidents
    ROADMAP.md                  now / next / later / done, linking to changes/
    CURRENT_STATE.md            what runs, last verification, what is in flight, next step
    decisions/ADR-NNN-<slug>.md why we chose X; never edited after acceptance, only superseded
    features/<name>.md          LIVING: how it works now (flow, components, data, states) and its invariants
    integrations/<service>.md   LIVING: each external service: access, calls, limits, failure behavior, testing
    changes/<date>-<slug>/      one folder per piece of work, kept forever
      brief.md                  product side: problem, journey, edge cases, done-when
      spec.md                   tech plan with a status
      report.md                 as-built evidence from diff + test output
      bug.md                    (bug fixes) symptom, repro, root cause, regression test
      incident.md               (prod incidents) impact, timeline, root cause, what would have caught it
    changes/<date>-plan-<milestone>/
      plan.md                   the milestone plan (/plan), executed by /autopilot
      report.md                 the milestone report: the tour of what was built and the status of every change
  docs/design/                  (UI projects, optional) visual files: brand-book.html, mockups/<change-slug>/, assets/
  docs/comms/<date>-<slug>/     (optional) output for people (text, PDF, slides, images) with comms.md listing its sources; see "Telling people"
```

A project may already keep some of this elsewhere (say `docs/decisions.md`, or a `CLAUDE.md` inside each feature folder). Don't force-rename working conventions. Record the project's real paths in the "Where things are" section of `AGENTS.md`, and every skill follows that map instead of the defaults above.

## Three kinds of truth, kept apart

This separation is the most important rule in the kit. Mixing them is exactly how docs start lying.

| Kind | Lives in | Says | Changes when |
|---|---|---|---|
| **Now** | `features/`, `integrations/`, `architecture.md`, `glossary.md`, `conventions.md`, `CURRENT_STATE.md` | how things are and work today | a change finishes (the report updates them) |
| **Intent** | `changes/*/brief.md`, `spec.md`, `ROADMAP.md` | what we plan, with a status | while the work is planned or in progress |
| **History & reasons** | `changes/*/report.md`, `bug.md`, `incident.md`, `decisions/` | what happened and why | never rewritten once done; superseded instead |

So:
- A plan never goes into `features/`. If someone wants to describe the future of a feature, it is a `Draft` spec in `changes/`.
- `features/` never copies code, JSON shapes, or API field lists. Those go stale silently. Point to the real file (the route, the generated type, the test) instead; a file reference cannot go stale without breaking visibly.
- But the design must not live only in specs. When a change ships, its "how it works" (components, data, flow, states) moves into the feature doc and `architecture.md`, explained at the level of components and data rather than functions and lines. A spec is history once it's done; nobody should have to dig through old specs to understand the system.
- A finished change folder is not edited again, except to fix a factual error or add a link. New work gets a new folder.

## Naming

- Change folders: `changes/YYYY-MM-DD-<slug>/`, with the issue reference when there is one: `changes/2026-10-12-web-80-freeze-header/`. The date is the day the work started.
- ADRs: `decisions/ADR-NNN-<slug>.md`, numbered in order, never reused.
- Feature docs: `features/<name>.md`, one per user-visible area (files, stats, checkout), not per component.

## Statuses

- Brief: `Draft` → `Ready`
- Spec: `Draft` → `Approved` → `In progress` → `Done` (or `Dropped`, with one line saying why)
- ADR: `Proposed` → `Accepted` → `Superseded by ADR-NNN` (or `Rejected`)
- Incident: `Open` → `Mitigated` → `Resolved` → `Actions done`

Only the owner moves a spec to `Approved` and an ADR to `Accepted`. An agent proposes; it does not approve its own plans.

## Sizing a change

Not every change needs every document. Pick the lane before starting, and say which one you picked.

| Lane | Examples | Documents |
|---|---|---|
| **Tiny** | typo, copy text, a config value, a dependency patch bump | none; just the PR |
| **Bug** | something behaves wrongly | `bug.md` (repro, root cause, regression test) → PR |
| **Normal** | a small feature, a contained refactor | `spec.md` → implement → `report.md` → PR |
| **Big** | a new feature, unclear product questions, touches several areas | `brief.md` → `spec.md` → implement → `report.md` → PR |
| **Spike** | "can this even work?" | `report.md` with findings only; the code is not merged |

Promote a change to a bigger lane as soon as it turns out bigger than it looked. Don't quietly let a "tiny" change grow into a feature.

## Keeping docs true

Update docs **in the same change** that makes them true, not "later". Later never comes, and the gap is where drift starts.

| You changed… | Update… |
|---|---|
| how a feature behaves, how it works, or one of its invariants | `features/<name>.md` |
| a module, a table or collection, or a main flow | `architecture.md` (modules, data model, main flows) |
| a new domain term or technical pattern | `glossary.md` |
| what the product can do | `product.md` "What it does" |
| how we call an external service, its limits, secrets or failure handling | `integrations/<service>.md` |
| an area's risk, blast radius or the rules for changing it | `critical.md` (owner-confirmed entries only) |
| how a critical area can fail, its test matrix, review checklist or runbook | `critical/<area>.md` |
| an architectural choice, a stack choice, or a security boundary | a new ADR (never edit an accepted one) |
| a token, a shared component, the brand or the voice | `design-system.md`, and its source first when the source is elsewhere (a Claude Design system, another repo), then `/design sync` |
| how screens are designed, their states, or when mockups are made | `design.md` |
| how to run, build, or deploy | `context.md` and/or `release.md` |
| a code rule or a tool | `conventions.md` and the tool config together |
| what must be tested | `testing.md` |
| the state of work | `ROADMAP.md` and `CURRENT_STATE.md` |

Before finishing any task, re-read the docs you touched and check they are still true against the code. When docs and code disagree, don't silently pick one: say which is wrong, with evidence, and ask if it isn't obvious.

Things that never go into docs: secret values (name the variable and where it lives instead), copied code, and claims you haven't verified. If something matters but is unverified, write it as an open question ("unverified: whether …").

## Writing for people

- Lead with the short version. Specs open with "In short", reports with a summary and a walkthrough, feature docs with a narrative. Precision comes after, for the implementer.
- Define a term the first time a doc uses it, and add it to `glossary.md`. Shorthand like "outbox", "skip-locked" or a project's internal names means nothing to someone who wasn't there.
- Use a diagram where a flow, a lifecycle or a data model is easier to see than to read. Write diagrams as Mermaid in the markdown (`flowchart`, `sequenceDiagram`, `stateDiagram-v2`, `erDiagram`): it renders on GitHub and in most editors, and it diffs like text.
- Show choices, not just results: the technical decisions a change makes, with their alternatives, belong where the owner will see them (the spec's decision table, the report's implementation decisions).
- The owner's preferred depth ("brief" or "detailed", recorded in the plan or the conversation) sets how much explanation to add; never less than a definition for every new term.

## Links, paths and identifiers

- Links and paths are repo-relative. Never `file:///`, a drive letter, or a path from one machine; they break for everyone else and on GitHub. `context.md` may say where a clone lives on the owner's machines; nothing else.
- A file in a sibling repository is written as `repo-name:path` (for example `web-app:docs/auth.md`), never as if it were in this repo.
- The "Where things are" map in `AGENTS.md` lists only paths that exist. A folder that isn't there yet stays out of the map until its first file is created.
- No personal identifiers: no private email addresses, phone numbers or personal account names. Name the role instead ("the owner's login, kept in the server env file"). An address the code really uses (a sender a parser matches) is fine; mark that line with `<!-- check-docs: ok -->`.

## Live facts

Anything a doc says about a running system (what's deployed, a live setting, a service's state, a value configured on a server) comes from a check run by the session that writes it, and the doc says so ("checked via <command>, <date>"). Never infer a live fact from code defaults, a config template or another doc. If you can't check, keep the previous statement or write "unverified". An upgrade or adoption never rewrites a live fact it didn't check.

## Checking docs

`scripts/check-docs.mjs` (next to this file) is the mechanical gate for docs: machine-specific paths and `file:///` links, broken links, files that don't exist, map entries that don't exist, personal emails, tests named in the risk map that aren't in the code, an outdated kit stamp, docs missing the sections their template requires (by the template marker), feature docs that `product.md` or `architecture.md` never link, and `product.md` calling something planned that already has a feature doc.

```bash
node <this skill's folder>/scripts/check-docs.mjs <repo-root>
```

Run it as the last step of anything that writes docs (adopt, upgrade, report, handoff, docs-check) and fix every error before calling the work done. Exit code 1 means errors; warnings need a look, not always a change. It needs Node; without Node, do the same checks by hand and say so. It checks form, not truth: `/docs-check` is what compares claims with the code.

## Critical areas

`critical.md` names the few areas where a mistake is expensive, so every skill takes extra care there. Agents propose; only the owner confirms or rejects. An unconfirmed area goes under "Candidates not confirmed" with the signal that triggered it. Until the owner decides, a candidate gets the default extra rules below anyway (fail safe: a mistake there is just as expensive before anyone has confirmed it). A rejected candidate is removed, with the reason in the change report.

Signals that make an area a candidate:
- money, prices, balances, matching or reconciliation logic;
- auth, permissions, identity checks, anything deciding who can reach what;
- deletion, overwrites, migrations and backfills;
- scheduled jobs or webhooks that write data without a person watching;
- writes to external systems (payments, messages sent to people, shared spreadsheets);
- files with many bug-fix commits in git history (`git log --format=%s -- <path>` full of "fix");
- anything named in an incident report.

What changes for a critical area, unless its entry says otherwise:
- never the tiny lane: at least a spec, with the threat check filled in;
- the break-it check is mandatory for the tests that guard it;
- the PR's blast radius and rollback sections name the area explicitly, and the release plan includes a prod spot-check;
- the owner reviews the change; an agent doesn't merge it.

Keep the map short. If everything is critical, nothing is.

**Area files.** `critical.md` stays a short index. An area gets its own `critical/<area>.md` (template `templates/docs/critical-area.md`) only when it has content with no other home: it spans several features or services (the path), it has failure scenarios worth listing, a test matrix, a review checklist, or a runbook. After an incident in an area, it always gets one. Invariants are never copied into an area file; it links to the feature and integration docs that define them, because two copies of a rule drift. When a change touches an area that has a file, read it: its test matrix feeds the spec's test plan, its checklist guides the PR, its runbook feeds the rollback plan.

## Template markers

Every doc made from a template carries one hidden line under its title: `<!-- agent-kit 1.7: template feature -->`. It says which template the doc follows and which version of it, so:
- an upgrade knows which sections a doc is missing instead of guessing from the file name;
- `check-docs` can check that a doc has the sections its template promises;
- an agent reading an old spec knows it was written with an older template and doesn't "fix" history.

The templates carry the marker, so a doc created from one gets it for free; keep it when you write the doc. Living docs (`features/`, `integrations/`, `critical/`, the top-level docs) are brought up to the current structure on an upgrade, and their marker is bumped with them. Records (`changes/`, `decisions/`) keep the marker they were written with; docs written before markers existed get `legacy` (`kit.mjs mark-docs` adds markers to a project that has none). The kit's own files carry the same kind of line (`skill pr`, `script check-docs`), which is how an upgrade tells the kit's files from the project's. A doc that deliberately departs from its template can say so with `<!-- check-docs: ok sections -->`.

## Kit skills inside the repo

By default the skills live in each person's tools (linked by `install.ps1` / `install.sh`). For a team, copy them into the repo so everyone, and every agent, uses the same version:

```bash
node <kit>/project-docs/scripts/kit.mjs install <repo> [--set core|all|a,b] [--tools claude,codex,antigravity]
node <kit>/project-docs/scripts/kit.mjs status <repo>
node <kit>/project-docs/scripts/kit.mjs uninstall <repo>
```

`install` copies the skills into `.claude/skills/` (Claude Code, and Cursor, which reads that folder), with `--tools codex` into `.agents/skills/` (Codex CLI; Cursor reads it too, so a repo with both shows each skill twice in Cursor), and with `--tools antigravity` into `.agent/skills/`; it writes `.agent-kit.json` with the version and a hash of every file. The core set is the daily work: project-docs, feature-brief, feature-spec, feature-report, bugfix, pr, explain, docs-check, resume, handoff, next. Running `install` again with a newer kit replaces only files nobody edited and lists the edited ones. The copies are the kit's: change them in the kit and reinstall, not in the repo. Commit the copies and the manifest in one PR. `uninstall` removes the copies and never the project's docs.

**Hooks (opt-in).** `kit.mjs hooks <repo> [--scope local|project] [--tools claude,cursor]` registers `scripts/hooks.mjs` with the tools: at session start a short state (≤ 400 tokens, the same as `kit.mjs next`); at the end of a turn that changed the docs, `check-docs`, silent when clean and errors-only otherwise, plus a one-time reminder about a missing report or a stale note; before a push to the main branch, a force push or a deploy command, a question to the owner. Local scope (the default) writes `.claude/settings.local.json` for one person; project scope writes `.claude/settings.json` for the team and needs the in-repo install. Cursor gets the end-of-turn hook only. The owner's own hooks are kept; `--remove` and `uninstall` take out exactly the kit's. Hooks are a net, not a guarantee: the rules in `AGENTS.md` and the skills still apply.

## Kit version

The docs structure is versioned. `AGENTS.md` carries the line `Docs structure: agent-kit X.Y`; `CHANGELOG.md` (next to this file) lists what each version adds and how to migrate. Skill behavior updates reach every project automatically; structure updates need a one-time upgrade per project via `/adopt-project` ("upgrade the kit docs"). A project with no stamp and no `integrations/` or `critical.md` is 1.0.

## Design

In a UI project, look questions (a color, a size, a font, how a button looks in each state) are answered from `design-system.md` and the tokens file it names, never invented in a component. When it lacks the answer, add the token or component through the design system (`/design`) rather than hard-coding a value. `design-system.md` names its **source**: when that is a Claude Design system or another repo, the md is an export with a sync date and is never edited directly. Visual files (the HTML brand book, mockups, exported assets) live in `docs/design/`, which agents open only when a task needs them.

## Telling people

The kit's optional skills that tell people what changed (`/announce` for text, `/one-pager` for a PDF, `/deck` for slides, `/visual` for images) share these rules. They exist because the usual failure is not bad writing but plausible claims: a feature that isn't built, a number nobody measured, an internal name the reader can't use.

1. **Facts only from sources.** Every claim (a feature, a number, a date, a fix) comes from a change, bug or incident report, the milestone report, a changelog entry, or a living doc (`product.md`, `features/`), and is listed in the piece's `comms.md` under Sources. Nothing from memory or from the conversation alone; no invented numbers or quotes; a fact that isn't in a source becomes a bracketed placeholder (`[launch date]`) the owner is told about. Whatever a report marks "not verified" is not stated as done. Specs, plans and the roadmap are intent: used only when the owner asks, and then worded as planned.
2. **Translate.** Say what changed for the reader, not how it was built: "you can undo a delete for 30 days", not "a soft-delete column and a purge job". Internal names, file paths, branch names and kit terms stay out unless the audience is the team.
3. **The audience's language.** Ask once when it isn't clear. Defaults: users get the product's UI language (`design.md` "UI language"); the team gets the language its docs are written in; partners and investors: ask. The kit's own files stay English.
4. **The look.** Visual output follows `design-system.md` (tokens, fonts, voice). In Claude Code, when its source is a Claude Design system, the Slides and Design artifact types install that system. Without a design system: a plain neutral look, and one line saying so.
5. **The owner approves and publishes.** The skills write local files and, in Claude Code and only after asking, private artifacts. Posting, sending, sharing a link or publishing is the owner's step; `comms.md` records "Approved by the owner <date>". The "no personal identifiers" rule applies here too.
6. **Rendering.** PDFs and PNGs are made from HTML with `node scripts/render.mjs <input.html> <output.pdf|png> [--size WxH] [--scale 2] [--wait ms]` (next to this file), which runs the Chrome, Edge or Chromium already installed; nothing is installed or downloaded. PDF page size comes from the page's `@page` CSS; a PNG needs `--size`. Exit code 2 means no browser: keep the HTML and tell the owner to open it and use Print → Save as PDF.
7. **Where it goes.** `docs/comms/<YYYY-MM-DD>-<slug>/`: `comms.md` (template `templates/changes/comms.md`: audience, scope, language, sources, message, outputs, what was left out) and the outputs. A revision replaces the outputs in the same folder; a new audience or scope gets a new folder. The folder is optional, a record like `changes/`, never fed back into the living docs, and `check-docs` doesn't scan it (it checks `AGENTS.md`, `CLAUDE.md` and `docs/agent/`).

## Gotchas: the lessons loop

When something bites (a bug that shipped twice, a tool that behaves surprisingly, a step everyone forgets), add one short entry to a **Gotchas** section in the doc where the next person will be looking when it matters: `release.md` for deploy surprises, `conventions.md` for code traps, `features/<name>.md` for feature traps, `testing.md` for test traps. Say what happens, why, and what to do instead. One incident, one line, written down the same day.

## Interviewing the owner

Several skills (new-project, adopt-project, feature-brief) ask the owner questions. They all follow these rules, adapted from the owner's vibe-kit:

- One question at a time, or at most three closely related ones in a single round. Wait for the answer before moving on.
- For categorical questions, offer concrete options plus "Other". Avoid bare yes/no questions: they hide the alternatives.
- Open-ended questions are for problems, goals and mindsets, where options would put words in the owner's mouth.
- Every question carries a recommended default, so the owner can just accept it. Say why it's the default in a few words.
- Never ask what is already answered in `product.md`, the issue, the code, or earlier in the conversation. Read first, ask about gaps.
- When a question has no good answer yet, record it as an open question and move on rather than stalling.

## Dependencies and licenses

New dependencies are allowed by default only under permissive licenses: MIT, Apache-2.0, BSD-2/3-Clause, ISC, MPL-2.0 (file-level copyleft, acceptable for libraries used unmodified), 0BSD, Unlicense, CC0. Anything copyleft or source-available (GPL, LGPL, AGPL, SSPL, BSL, Elastic, "Commons Clause") needs the owner's explicit approval and an ADR, because it can change what the project is allowed to do with its own code. Check the license before adding a dependency, mention it in the spec, and prefer a CI license check where the stack has one (see `conventions.md`).

## Cross-tool entry point

`AGENTS.md` holds the real rules because most coding agents read it: Cursor, Codex CLI and Antigravity read it natively (Codex also reads nested `AGENTS.md` files from the repo root down to the folder it starts in). Claude Code reads `CLAUDE.md`, which imports it with a single `@AGENTS.md` line and adds only Claude-specific notes. Antigravity gives `GEMINI.md` priority over `AGENTS.md`, so use `GEMINI.md` only for Antigravity-only notes, never for a second copy of the rules. For a tool that reads none of these, add a one-line pointer in that tool's own rules file. One copy of the rules, many pointers: two copies always drift.

These skills work the same in Claude Code, Cursor and Antigravity: each tool loads skill folders containing a `SKILL.md`, and the kit's install script links the same folders into each tool's skills directory (or `kit.mjs install` copies them into the repo, see above). Skills refer to each other by relative path (`../project-docs/…`), so they work wherever the kit is installed. Where a skill mentions a tool feature (a multiple-choice question UI, background sessions, worktrees), use the equivalent if the current tool has one and continue without it if not.

## Templates

All templates live in `templates/` next to this file. Read the one you need when you need it.

| Template | Becomes |
|---|---|
| `templates/root/AGENTS.md` | `AGENTS.md` |
| `templates/root/CLAUDE.md` | `CLAUDE.md` |
| `templates/docs/product.md` | `docs/agent/product.md` |
| `templates/docs/glossary.md` | `docs/agent/glossary.md` |
| `templates/docs/context.md` | `docs/agent/context.md` |
| `templates/docs/architecture.md` | `docs/agent/architecture.md` |
| `templates/docs/conventions.md` | `docs/agent/conventions.md` |
| `templates/docs/testing.md` | `docs/agent/testing.md` |
| `templates/docs/release.md` | `docs/agent/release.md` |
| `templates/docs/design-system.md` | `docs/agent/design-system.md` (UI projects) |
| `templates/docs/design.md` | `docs/agent/design.md` (UI projects) |
| `templates/docs/ROADMAP.md` | `docs/agent/ROADMAP.md` |
| `templates/docs/CURRENT_STATE.md` | `docs/agent/CURRENT_STATE.md` |
| `templates/docs/adr.md` | `docs/agent/decisions/ADR-NNN-<slug>.md` |
| `templates/docs/feature.md` | `docs/agent/features/<name>.md` |
| `templates/docs/integration.md` | `docs/agent/integrations/<service>.md` |
| `templates/docs/critical.md` | `docs/agent/critical.md` |
| `templates/docs/critical-area.md` | `docs/agent/critical/<area>.md` |
| `templates/changes/brief.md` | `changes/<date>-<slug>/brief.md` |
| `templates/changes/spec.md` | `changes/<date>-<slug>/spec.md` |
| `templates/changes/report.md` | `changes/<date>-<slug>/report.md` |
| `templates/changes/bug.md` | `changes/<date>-<slug>/bug.md` |
| `templates/changes/incident.md` | `changes/<date>-<slug>/incident.md` |
| `templates/changes/plan.md` | `changes/<date>-plan-<milestone>/plan.md` |
| `templates/changes/plan-report.md` | `changes/<date>-plan-<milestone>/report.md` (written by /autopilot) |
| `templates/changes/comms.md` | `docs/comms/<date>-<slug>/comms.md` (written by /announce, /one-pager, /deck, /visual) |
| `templates/github/feature-issue.yml` | `.github/ISSUE_TEMPLATE/feature.yml` |
| `templates/github/bug-issue.yml` | `.github/ISSUE_TEMPLATE/bug.yml` |

Text inside `<!-- … -->` in a template is guidance for whoever fills it in. Follow it, then delete it; it never stays in a finished doc. Leave out a section that genuinely doesn't apply rather than padding it; an honest "None" is information, filler is not.
