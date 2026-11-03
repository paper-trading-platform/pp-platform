---
name: handoff
description: End a work session by leaving the project's docs true for whoever comes next (another session, another tool, the owner next week): update docs/agent/CURRENT_STATE.md from what actually happened (commands run, results seen, git state), tick finished spec tasks, move ROADMAP items, record half-done work and blockers, and add any gotcha learned. Use when the user says "handoff", "wrap up for today", "let's stop here", "save progress", "I'll continue later", "switching to Cursor", or at the natural end of a long session, before context runs out.
---
<!-- agent-kit 1.7: skill handoff -->

# Handoff

The note you leave is all the next session will know. It must be true, short, and point at the next concrete action. Write it from facts gathered now, not from memory of the conversation.

Template: `../project-docs/templates/docs/CURRENT_STATE.md`.

## 1. Gather facts

- `git status --short`, current branch, `git log --oneline` for this session's commits, `git diff --stat` for uncommitted work.
- What ran and its result: the last gate run (command, pass/fail counts, when). If code changed after the last run and the gate is quick, run it again now and use that result.
- What's deployed or running, if this session changed it.
- The change in flight: which spec tasks are actually done (check the code, not just the conversation).

## 2. Update the docs

- `CURRENT_STATE.md`: Updated date; Running (only from a check run in this session, with "checked via <command>"; otherwise keep the previous line);  Last verified (command → result, date); In flight (change folder, status, next task); Half-done / uncommitted (what, where, why it was left); Blocked / needs owner; Next step (one concrete action). About ten lines. Replace stale lines; it's a snapshot, not a log.
- The spec: tick finished tasks; if the plan changed during work, update it and note the change (the report will list it as a deviation).
- `ROADMAP.md`: move items whose status changed.
- A Gotcha, in the doc where the next person will look, for anything that surprised you this session.
- If the change is finished, suggest `/feature-report` (or `bug.md` via `/bugfix`) instead of only updating the state.

## 3. Close

Run `node ../project-docs/scripts/check-docs.mjs <repo-root>` and fix its errors.

Show the owner the new `CURRENT_STATE.md` content. Mention anything uncommitted and ask whether to commit it; don't commit or push on your own. If something important couldn't be verified, say so in the note itself ("unverified: …").
