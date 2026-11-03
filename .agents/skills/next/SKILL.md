---
name: next
description: Tell the owner which command to run next on this project, and why, in three lines: gathers the project's state with `kit.mjs next` (CURRENT_STATE age, specs by status, specs finished without a report, approved plan rows waiting, branches not merged, uncommitted work, the kit stamp, check-docs errors), reads the change in flight, and answers "run this, because, then". Use whenever the user asks "what next", "що далі", "що запустити", "what should I run", "where am I", "what's left", "which skill now", or seems unsure how to continue. Not for a full catch-up after a break (that's /resume) or for product ideas (that's /brainstorm).
---
<!-- agent-kit 1.7: skill next -->

# Next

The kit has many commands, and the right one depends on where the project stands: a spec waiting for approval, a change built but not reported, a stale handoff note, docs that drifted. The owner shouldn't have to remember which applies. This skill looks, then answers in three lines.

## 1. Gather the state

Run, from the project root:
```bash
node ../project-docs/scripts/kit.mjs next <repo-root> --json
```
It only reads (docs, `git status`, branches) and prints the state plus ordered suggestions, each with its reason. Without Node, do the same by hand: read `CURRENT_STATE.md`, list `docs/agent/changes/*/spec.md` by status and whether each has a `report.md`, run `git status --short` and `git branch --no-merged <base>`, compare the `AGENTS.md` stamp with `../project-docs/CHANGELOG.md`, and say you did it by hand.

## 2. Weigh it

The script's order is mechanical: doc errors first, then work in progress, reports owed, approved specs, drafts, unmerged branches, an outdated stamp, a stale note, and `/brainstorm` when nothing is waiting. Read `CURRENT_STATE.md` "In flight" and "Next step", and the change in flight's spec, and adjust when they say more than the script can see: the owner said to stop on something, a blocker is written down, a spec is In progress but the note says it is blocked on the owner. When you change the order, say why.

## 3. Answer

Three lines, no more:
- **Run:** the command (`/feature-report`, `/autopilot`, `/pr`, a specific spec to continue), ready to type.
- **Because:** the evidence (the spec and its state, the error, the dates).
- **Then:** the step after it.

Then offer to start it. Don't start anything without the owner's word: this skill only reads.
