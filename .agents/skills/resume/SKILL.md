---
name: resume
description: Start a work session on a project by reading its handoff note (docs/agent/CURRENT_STATE.md), the change in flight and the roadmap, checking cheaply that the note is still true (git state, new commits since, whether the gate and the service match what it says), and giving the owner a short "where we are / what's next" summary before doing anything. Use at the beginning of a session or when the user says "resume", "where were we", "continue", "what's the status", "catch me up", "what's next on <project>", or returns to a project after a break, or switches over from another tool.
---
<!-- agent-kit 1.7: skill resume -->

# Resume

An agent starts every session with no memory. The handoff note exists so the first minutes go to work, not to rediscovering the project. But a note can be stale (someone else worked, a service stopped), so trust it only after a quick check.

## 1. Read

- `AGENTS.md` (or `CLAUDE.md`): rules and the "Where things are" map.
- `docs/agent/CURRENT_STATE.md`: the note.
- The change in flight it points to: the spec's status and next unticked task, the brief's "done when".
- `ROADMAP.md` → Now.

If there's no `CURRENT_STATE.md`, say so, summarize from git and the roadmap instead, and suggest `/handoff` at the end of this session (and `/adopt-project` if there's no `docs/agent/` at all).

## 2. Check the note against reality (cheap, read-only)

- `git status`, current branch, and commits since the note's "Updated" date (`git log --since=<date> --oneline`). Anything the note doesn't mention means someone worked after it.
- Uncommitted or half-done work the note mentions: is it still there?
- "Running" claims and other live facts: check them read-only where it's cheap (e.g. `systemctl --user is-active`, a health URL, `docker ps`, the app's own API). Don't start, stop or restart anything. A live claim without "checked via" is unverified until you check it; if it turns out wrong, say so first, before anything else, because people act on it.
- "Last verified": if it's old or the code changed since, say so; run the gate only if it's fast and the owner would expect it.
- Kit version: compare the `Docs structure: agent-kit X.Y` stamp in `AGENTS.md` with `../project-docs/CHANGELOG.md`. If the project is behind, mention it in one line and offer "upgrade the kit docs".

## 3. Summarize, then stop

Give the owner five lines or so:
- **Where we are**: the change in flight and its status.
- **Since the note**: new commits, differences from what it says (or "matches").
- **Next step**: the concrete next task.
- **Needs you**: decisions, approvals or setup waiting on the owner.
- **Risks**: anything that looked wrong (a stopped service, a failing gate).

Then ask whether to continue with the next step, unless the user's message already said what to do. Don't start changing things as part of resuming.

If the note was stale, offer to correct `CURRENT_STATE.md` now.
