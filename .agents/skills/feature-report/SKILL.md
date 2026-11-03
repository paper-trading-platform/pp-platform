---
name: feature-report
description: After a change is implemented, write the as-built report (changes/<date>-<slug>/report.md) from the actual diff and real test runs, not from memory: done-when check with evidence, a deliberate "break it, watch the test fail" check on key tests, deviations from the spec, what was and wasn't verified. Then update the living docs (features/<name>.md, ROADMAP, CURRENT_STATE, spec status). Use whenever implementation of a planned change is finished or the user says "done", "wrap up", "write the report", "close out this feature", "what did we actually ship", or before opening a PR for spec'd work. Not for bug fixes (bugfix writes bug.md) or tiny changes.
---
<!-- agent-kit 1.7: skill feature-report -->

# Feature report

A report is evidence, not a story. Everything in it will be read as verified: by the owner, by the PR reviewer, by the next agent. So the whole skill comes down to one rule: **write only what you have just checked, and say plainly what you haven't.**

The conversation remembers intent; the diff and the test output remember what actually happened. When they disagree, the diff wins and the disagreement goes into "Deviations".

## 1. Read the plan and the conventions

- `../project-docs/SKILL.md` and the templates `templates/changes/report.md` and `templates/docs/feature.md` there.
- The change folder: `spec.md` (tasks, test plan, "needs from the owner") and `brief.md` if present ("done when").
- The project's `AGENTS.md` map, `testing.md`, and `features/<name>.md` for the area.

## 2. Collect the evidence

**What changed.** Find the base (usually the branch's merge-base with the main or staging branch, per `release.md`) and read the full diff, not only the stat:
```bash
git merge-base HEAD <base-branch>
git diff <base>...HEAD --stat
git diff <base>...HEAD
git status --short          # uncommitted work is part of the change too, or a leftover
```

**Does it pass.** Run the project's real gate commands (from `AGENTS.md` / `testing.md`): tests, lint, typecheck, build. Capture the actual output lines that matter (counts, failures). If anything fails, the report says so and the change is not done; don't paper over it, and don't mark the spec `Done`.

**Do the key tests mean anything.** For the 1–3 tests that guard the most important behavior of this change, do the break-it check. When the change touches an area in `critical.md`, the check is mandatory for every test that guards that area, and a missing or failed check means the report can't call the change done:
1. Make a small deliberate break in the code under test (flip a condition, return early, remove the line that does the work).
2. Run just that test; it must go red. Record the failing assertion.
3. Restore the code exactly (`git diff` on that file must show nothing from your break; `git stash`/`git checkout -- <file>` only if the file had no other uncommitted edits).
4. Run it again; green.

A key test that stays green when its behavior is broken is a finding: report it under Tests and Follow-ups, don't hide it. Never leave a deliberate break in the tree; check `git status`/`git diff` after the last restore.

**Was it seen working.** Note any manual or end-to-end checks actually done (what, where, what was seen). Things that were not checked (a real device, prod-like data, a concurrent case) go under "not verified".

## 3. Write the report

Create `report.md` in the change folder from the template; delete the `<!-- -->` guidance. The report has two jobs: evidence for the reviewer, and an explanation for the owner, who may not have watched the work happen.

- **How it works now**: a walkthrough of what was built, written for someone who didn't write it: the flow in a few sentences, a Mermaid diagram, and a reading path through the code ("start at `X`, which does …; then `Y`, which …"). Define every term the first time. Match the owner's preferred depth when the plan records one.
- **Implementation decisions**: choices made while building that the spec didn't settle (a library, a data shape, a retry policy, a shortcut), with why and the alternatives. This is how the owner sees decisions instead of discovering them later. "None" is valid.
- **Done-when check**: one row per criterion from the brief (or the spec if there is no brief). Result is ✅ only with evidence you can point to (a test name and its result, a command output, a screenshot path). A criterion that's implemented but untested is ⚠️, with what's missing. One that isn't done is ❌. Don't round up.
- **Tests**: what was added (by behavior), the break-it results, and the full-run result with the command.
- **Deviations from spec**: compare spec tasks and its Design section with the diff. Anything done differently, skipped, or added: what and why. Unticked spec tasks are deviations unless explained.
- **Verification**: commands and results, then a plain list of what was not verified.
- **Follow-ups**: known gaps, debt, the failed break-it checks, ideas that came up. Each is either kept here or, after the owner's OK, filed as an issue (via the project's board skill if it has one).

## 4. Update the living docs

This is what keeps the "now" docs true, and what stops the design from living only in an old spec. Do it in the same pass:

- `features/<name>.md`: rewrite to describe how the feature works **now**: its "How it works" section (narrative, diagram, components, data it owns, states) and its invariants (each with its reason). Update the reading path in "Where to look" and add a line to History linking this report. No plans, no copied code or JSON. If the feature doc didn't exist, create it from the template.
- `architecture.md`: every module, table or collection, and main flow this change added or changed appears in the Modules table, the Data model and Main flows. A table that exists in the code but not in the data model is a doc bug.
- `glossary.md`: every new term the change introduced (domain or technical), one line each.
- `product.md` "What it does": when the change adds a capability a user would name.
- `integrations/<service>.md`: update for any external service whose usage changed (endpoints, secrets, limits, failure handling).
- `critical/<area>.md` for any touched area that has one: every test in its matrix still exists and passes (record the break-it date for those you checked); update the path, scenarios or runbook if the change altered them.
- `spec.md`: tick finished tasks; set `Status: Done` only if the gate passed and every ❌ is explained and agreed as a follow-up. Otherwise leave `In progress` and say why.
- `ROADMAP.md`: move the item to **Done** (newest first, linking the report), or leave it in **Now** with the remaining step.
- `CURRENT_STATE.md`: the last verification (command → result, date) and the next step. Change "Running" only from a check you ran now (project-docs "Live facts").
- A Gotcha, if something bit during the work, in the doc where the next person will look (see project-docs, "lessons loop").

Then fill the report's **Docs updated** table: one row per living doc, each answered "updated: what" or "not needed: why". Don't leave a row blank and don't delete rows; the table is how a skipped overview doc becomes visible. `check-docs.mjs` warns when the section is missing, when a feature doc isn't linked from `product.md` and `architecture.md`, and when `product.md` still calls something planned that has a feature doc.

Don't change accepted ADRs; if the implementation forced a different decision, draft a superseding ADR as `Proposed` and flag it.

Then run `node ../project-docs/scripts/check-docs.mjs <repo-root>` and fix every error it reports.

## 5. Report back

In a few lines, plus the "How it works now" walkthrough when the owner wasn't following the work: the report path, the done-when tally (e.g. 5 ✅, 1 ⚠️), anything that failed or wasn't verified, the docs updated, and the next step (usually `/pr`). Don't claim it's ready to merge if the gate failed or a criterion is ❌.
