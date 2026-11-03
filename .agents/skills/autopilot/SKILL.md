---
name: autopilot
description: Build a planned milestone without hand-holding: take the approved specs from a plan (changes/<date>-plan-<milestone>/plan.md) in dependency order and, for each, implement task by task with tests, run the gate, write the as-built report, commit on its own branch, update the plan and CURRENT_STATE, and move on; stop and ask only when something genuinely needs the owner (a failing gate it can't fix, a spec that turns out wrong, a line to cross, an outward-facing step not pre-approved). Use when the user says "autopilot", "build the plan", "build all approved specs", "implement everything in the plan", "work through the roadmap on your own", or after /plan when they want the agent to do the building.
---
<!-- agent-kit 1.7: skill autopilot -->

# Autopilot

Autopilot turns approved specs into finished, reported, committed changes, one after another, while the owner does something else. It is only as safe as its stopping rules, so most of this skill is about when to stop.

Read first, from the skills next to this one: `../project-docs/SKILL.md`, `../feature-report/SKILL.md` (the report procedure, including the break-it check) and `../handoff/SKILL.md`. In the project: `AGENTS.md` (rules, gate), the plan, `testing.md`, `critical.md`, `release.md`.

## Before starting

- Find the plan (`changes/*-plan-*/plan.md`; ask which if there are several) and read its **autopilot permissions**. Anything not listed there as allowed is not allowed.
- The working tree must be clean and the gate must pass on the base branch. If not, stop and report; building on a red or dirty base hides whose fault the next failure is.
- A spec whose Design section says a mockup is required (a `Mockups:` line with a link but no `approved <date>`, or none at all for a UI change when the plan's preference is "always") is not built: stop and ask for the approval. For changes built from an approved mockup, the report's done-when table gets a manual row "matches the mockup".
- Only specs with status `Approved` are built, in the plan's order, and only when every change they depend on is done. Skip `Draft` specs and say so.

## For each approved change

1. **Branch** from the base in `release.md` (`<type>/<slug>`), or from the previous change's branch when the plan says changes stack. Set the spec to `In progress` and mark the plan row.
2. **Build task by task** in the spec's order. Write the tests the task names alongside the code, run them, then run the full gate before moving to the next task. Tick each task as it passes.
3. **When the gate fails**, fix it. After three honest attempts on the same failure, stop.
4. **When reality disagrees with the spec** (an API doesn't exist, an assumption was wrong), make the smallest adjustment that keeps the spec's intent, and record it under the report's "Deviations". If the intent itself has to change, stop.
5. **Report**: follow feature-report: evidence from the diff and real test output, the break-it check (mandatory for critical areas), done-when table, and the "Docs updated" table with every row answered. Each change updates the overview docs too (`product.md` "What it does", `architecture.md` modules, data model and main flows), not only its feature doc; over a long run, that is what drifts first.
6. **Commit** on the branch in the repo's style, with nothing secret-shaped in the diff. Push or open a PR only if the plan's permissions allow it; never merge.
7. **Hand off**: update the plan row (done, branch, report link, anything the owner must look at), the milestone report's Status table (see Finish) and `CURRENT_STATE.md`, so a stop at any point can be resumed with `/resume`. Run `node ../project-docs/scripts/check-docs.mjs <repo-root>` and fix its errors.
8. **Checkpoint**: if the plan's preference is "review after each change", stop here and give the owner the report's "How it works now" walkthrough and its implementation decisions, then wait for questions or a "continue". Otherwise go on.

Technical decisions that come up during the build and aren't in the spec follow the plan's preference: "ask me" means stop and ask; "decide and record" means take the recommended option and record it in the report's implementation decisions.

Then continue with the next change.

## Changes added during the run

When the owner asks for something new mid-plan (often on seeing a mockup or a result), it becomes a row in the plan before any code: lane, dependencies, and at least a short spec with "In short", the technical decisions, the test plan and the tasks. Only a tiny-lane tweak skips the spec, and the plan row says so. A change built without a spec has no record of what was intended, so its report has nothing to be checked against.

## Waiting work

Keep count of changes that are built but wait for the owner (a mockup, a live check, a review). When three or more are waiting, say so at the next checkpoint before building more: list them, suggest the order to clear them, and recommend merging the confirmed ones first. Long stacks of unmerged branches turn one review into a hard merge.

## Stop and ask when

- the gate keeps failing after three attempts, or the base was red;
- a spec's intent turns out wrong or impossible;
- the work would cross a line: a security boundary, an accepted ADR, the architecture, a non-permissive license, anything in `critical.md` beyond what the spec already approved;
- the next step is outward-facing and not pre-approved (push to a shared branch, deploy, a migration or data change on a real environment, a message, a board change);
- a decision belongs to the owner (product question, naming, cost).

When stopping: leave the branch committed and clean, write exactly what's blocked and what you'd recommend into the plan, the milestone report (State: stopped at …) and `CURRENT_STATE.md`, and end the run with a short summary. Don't skip ahead to later changes that depend on the blocked one; independent changes may continue if the plan allows it.

## Critical areas

Changes touching an area in `critical.md` are built and reported like the others, but their PR always waits for the owner's review, and their report must show the break-it check for every guarding test.

## Finish: the milestone tour

The tour is written down, not only told: `changes/<date>-plan-<milestone>/report.md`, next to the plan, from the template `../project-docs/templates/changes/plan-report.md`. Create it after the first change and update it at every checkpoint and stop, so a run that stops halfway still leaves one; at the end, complete it. Facts come only from the change reports, the plan and the diff. Then tell the owner the same in short, with the link.

It holds two things.

1. **A tour of what was built**, so the owner understands the result without reading every report: the updated architecture diagram (from `architecture.md`), a plain explanation of how the new pieces work together (the main flow from trigger to result), the data that now exists, the implementation decisions worth knowing across all changes, and new glossary terms. Point to each feature doc for detail.
2. **A status table**: change → status (done / blocked / skipped), branch, tests, report link, what needs the owner.

And, collected from the change reports, what wasn't verified and the open follow-ups. Add the report to the plan's header and Log, and run `node ../project-docs/scripts/check-docs.mjs <repo-root>`.

Suggest the next step: reviewing the branches or PRs, or answering the blocking question. Offer to walk through any part in more depth with `/explain`.

## Working in parallel

Sequential is the default and the safe choice. If the tool supports separate sessions or git worktrees and the plan marks changes as independent, they may be built in parallel, each in its own worktree and branch, never two builders on the same files.
