---
name: adopt-project
description: Bring an existing repository into the project-docs structure (AGENTS.md, docs/agent/ with product, context, architecture, conventions, testing, release, features = true now, changes = plans and history, decisions = ADRs) by reading the code and existing docs first, listing every place docs and code disagree, asking the owner only about gaps, and never losing information. Use whenever the user wants to "set up docs", "add the agent structure", "adopt the kit", "migrate the docs", "clean up the specs", "make this repo agent-ready" in a project that already has code, or when docs are known to be stale or mixed with plans. Also use it to re-run on an adopted project after the templates change. For a brand-new empty project use new-project instead.
---
<!-- agent-kit 1.7: skill adopt-project -->

# Adopt an existing project

Adoption turns whatever a project has today (a README, a CLAUDE.md, a folder of specs that mix the present with wishes) into docs an agent can trust. The hard part is not writing files; it's **not making things worse**: no lost knowledge, no new false statements, and no silent decisions on the owner's behalf.

Read `../project-docs/SKILL.md` first. It defines the target structure, the three kinds of truth, statuses and naming. Templates are in `../project-docs/templates/`.

## Upgrade mode

When the project already has the structure (an `AGENTS.md` with a "Where things are" map and `docs/agent/`), don't redo the adoption. Read the stamp line `Docs structure: agent-kit X.Y` (no stamp and no `integrations/` or `critical.md` means 1.0), read `../project-docs/CHANGELOG.md`, and apply only the **Migration** steps of newer versions, in order. Ask the owner only where a step needs facts the code can't give (for example which candidate critical areas to confirm). Then bump the stamp and add a short `changes/<today>-kit-upgrade-<X.Y>/report.md` listing what was added. The ground rules below still apply, and so does step 7: an upgrade ends with the doc-check script and a docs-check pass on everything it wrote, because new docs written from code are where false claims slip in. An upgrade doesn't touch live facts in `CURRENT_STATE.md` unless it checked them.

## Ground rules

- **Docs only.** Adoption changes documentation. It doesn't change code, configs, CI or deploys. Anything that should change there becomes a follow-up or a Draft spec. If you find something risky in the code or a live setting (a security boundary wider than the docs claim), stop and tell the owner right away; don't wait for the final report and don't fix it yourself.
- **Nothing is lost.** Every sentence in an existing doc ends up in exactly one place: kept (true now), moved (a plan goes to a Draft spec in `changes/`), or dropped as false, listed in the baseline report with its reason and evidence. Deleting is never the first move.
- **Code is the truth for "now"; the owner is the truth for "why".** Describe how things work from the code. Don't invent reasons: if a decision's reason isn't written anywhere, ask, or record it as unknown.
- **Keep working conventions.** If the project already keeps decisions in `docs/decisions.md` or invariants in feature-level `CLAUDE.md` files, map them in `AGENTS.md` "Where things are" instead of renaming them. Rename only what is actively misleading.
- **Someone else's work in progress stays theirs.** Plans and drafts by other people or sessions move to `changes/` as Drafts with their content preserved; adoption doesn't edit, approve or drop them.

## 1. Make it safe to edit

Work on a dedicated branch, so the whole adoption is one reviewable diff and can be thrown away: `git switch -c docs/agent-kit` (or a separate worktree, `git worktree add ../<repo>-docs docs/agent-kit`, when the owner's checkout has work in progress). Don't commit unless asked; the owner reviews the diff.

When the repo has no commits, or the docs you'll touch have uncommitted changes you can't branch away from, also copy those docs (`CLAUDE.md`, `AGENTS.md`, `README.md`, `docs/`, any `.cursor/` or `.agent/` rules) to a lasting, visible place next to the repo: `../<repo>-docs-backup-<YYYY-MM-DD>/`. Never into a tool's temporary or scratch folder, which may be cleaned up. Tell the owner the path, and recommend a first commit.

## 2. Inventory

List every agent- or human-facing doc and every source of facts:
- Docs: `README*`, `CLAUDE.md`, `AGENTS.md`, `docs/**`, feature-level `CLAUDE.md`, `.cursor/rules`, `.agent/`, `.github/` templates, specs folders.
- Design facts (UI projects): a tokens or theme file (CSS custom properties on `:root`, a Tailwind `theme`, a typed theme object, SCSS variables), a components or `ui/` folder, an icon set, fonts, and design links in the docs (Claude Design, Figma). Confirm a theme file is actually imported by the app before treating it as the source.
- Facts: package manifests and scripts, lint/format/type configs, test setup and test files, CI workflows, Dockerfiles, deploy scripts, systemd units, `.env.example`, the config loader in code, route definitions, module layout.

## 3. Read the code and build the "now" picture

Find the entry point, the modules, the config loader (every variable, its default), the routes, the data stores, the external services, and where tests live. Run the gate commands if they're cheap (tests, lint, typecheck, build) and record the real result; a gate that doesn't pass today is a fact for `CURRENT_STATE.md`, not a reason to stop.

Build the explanation as well as the facts: the main flows end to end (what triggers them, which modules they pass through, what data they change), the data model (every table or collection, what one row means, how they relate), and the project's own vocabulary (domain terms and internal names the code uses). These become `architecture.md`, the features' "How it works" and `glossary.md`.

If the app runs somewhere else (a server, a container, a deploy target), check that what's deployed was built from the code you're reading (compare file hashes of the source, or the build time against the last edits). "Now" means what is actually running; if the two differ, say which one each doc describes.

Plans are often partly built already. Check each planned item against the code; roadmaps tend to lag behind the work.

## 4. Classify what the docs say

Go through existing docs claim by claim and mark each one:

| Mark | Meaning | Goes to |
|---|---|---|
| **true** | matches the code | the right "now" doc (`features/`, `architecture.md`, `context.md`, …) |
| **plan** | describes something that doesn't exist yet | a Draft `spec.md` in `changes/<date>-<slug>/`, content preserved, with a line saying where it came from |
| **false** | contradicts the code | dropped from "now" docs; listed in the baseline report with doc line → code evidence |
| **decision** | a reason or choice | an ADR (existing ones are kept as they are) |
| **unknown** | can't be checked from here | kept, marked "unverified", and asked about |

Copied code, JSON shapes and field lists are not kept in "now" docs even when currently true: replace them with a pointer to the real file (generated types, the route, the test). Keep the rest of the explanatory text.

A plan that would cross a line (security boundary, an accepted ADR, the stack) gets a Proposed ADR next to its Draft spec, so the decision is visible.

## 5. Ask only about gaps

Follow the interview rules in project-docs. Typical gaps: why the project exists and its non-goals (`product.md`), which odd-looking choices are deliberate, what's in progress and who owns it, which side is right when docs and code disagree and the code might be the bug. Batch the conflict questions into one list with a recommended answer for each. When running without the owner, use the recommended answer, mark it as an assumption in the baseline report, and continue.

## 6. Write the structure

Create or update, from the templates:
- `AGENTS.md`: all existing non-negotiable rules carried over (reworded only for clarity, never weakened), the real commands, the "Where things are" map. `CLAUDE.md` becomes `@AGENTS.md` plus Claude-only notes.
- `docs/agent/product.md` (including "What it does", linked to the features, and "How it fits", one diagram of who and what talks to the project), `glossary.md` (domain terms and internal names found in the code and docs; ask the owner to correct definitions you had to infer), `architecture.md` (modules, data model with a diagram, main flows), `context.md`, `conventions.md` (from the real configs; record gaps like "no CI runs tests" as gaps, not as rules), `testing.md` (real commands and what's enforced, plus the policy table), `release.md` (from scripts and CI). For a UI: `design-system.md` from the design facts (template `design-system`; Source = the tokens file, or the linked Claude Design system after `../design/SKILL.md` reuse; every token family points at its file; what can't be found is "not defined yet", never invented) and `design.md` (process). An existing design doc is split, nothing lost: look → `design-system.md`, process → `design.md`. No design facts at all: no `design-system.md`, and a ROADMAP item "run /design".
- `critical.md`: propose candidate areas from the signals in project-docs ("Critical areas"), each with its evidence; write as confirmed only the ones the owner confirms, the rest under "Candidates not confirmed". Unattended, everything stays a candidate (and candidates get the default extra rules until the owner decides). For confirmed areas that span several features or services, or have a runbook or test matrix worth writing down, propose a `critical/<area>.md` and write it after the owner agrees.
- `AGENTS.md` stamp line `Docs structure: agent-kit X.Y`, with the current version from `../project-docs/CHANGELOG.md`.
- `integrations/<service>.md` for every external service the code talks to (find them via HTTP clients, SDK imports, webhook routes and secret names): access and secret names, what we call, limits, failure behavior, testing. Ask the owner for what code can't show (whose account, rate limits from experience, known outages).
- `features/<name>.md`: rewritten to "now only": purpose, "How it works" (narrative, diagram, components, data, states), invariants with reasons, boundaries, a reading path, gotchas, history. Keep existing numbering or file names if links depend on them.
- `changes/<today>-adoption-baseline/report.md`: the state at adoption (what runs, gate results), the mapping (old doc → new place), every claim dropped as false with evidence, conflicts resolved and still open, assumptions made, follow-ups (CI gaps, missing tests, risky defaults).
- `changes/<date>-<slug>/spec.md` Drafts for moved plans, and Proposed ADRs where a plan crosses a line. A moved plan keeps its original text verbatim below a line, with a short status table on top (each part: built / partly / not built, checked against the code) and a note that it must be re-specced with /feature-spec before work starts.
- `ROADMAP.md` (Now / Next / Later / Done, linking change folders) and `CURRENT_STATE.md`, whose "Running" and other live facts come only from checks you ran (project-docs "Live facts").

Throughout: repo-relative links and paths only, files in sibling repos as `repo-name:path`, no personal emails or account names, map entries only for paths that exist (project-docs "Links, paths and identifiers").

Existing ADRs stay untouched apart from adding a `Status:` line if they lack one. Don't renumber them.

## 7. Check and report

1. Run `node ../project-docs/scripts/check-docs.mjs <repo-root>` and fix every error.
2. Do a docs-check pass (`../docs-check/SKILL.md`) on every doc you wrote: each concrete claim (names, defaults, status codes, limits, function names, live settings) checked against the code or a live check. Anything you can't back with a file reference or a check is removed or marked unverified.

Then tell the owner, briefly: what was created and moved (with the backup path), how many claims were dropped as false, the open conflicts and decisions (decisions first), anything risky found in code or settings, and the follow-ups. If a team works on the repo, offer to copy the kit's skills into it (`node ../project-docs/scripts/kit.mjs install <repo-root>`), so teammates and their agents get the same skills. Offer the opt-in hooks the same way (`node ../project-docs/scripts/kit.mjs hooks <repo-root>`; `--scope project` for a team). Don't commit.
