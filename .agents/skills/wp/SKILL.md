---
name: wp
description: Run one work package (WP) of this project end to end, following the WP checklist in AGENTS.md. It covers preflight checks, the WP branch from its base tag, the build in the spec's build mode, the acceptance checks, the Result section of docs/wp/<ID>.md, the squash merge (or asking the owner, for critical areas), and the state updates. Use whenever the user says "/wp E0.3", "$wp E0.3", "work on E0.3", "implement WP E6.3", "do the next WP", "continue the WP", "close out E0.2", or "comparison run of E6.3 with codex". With no ID, it proposes the next Ready WP. Not for writing a missing spec from scratch (use feature-spec into docs/wp/<ID>.md) or for bugs outside a WP (use bugfix).
---
<!-- project skill (pp-trade), not part of agent-kit. Source: .claude/skills/wp/; .agents/skills/wp/ is a copy made by `make sync-skills`. -->

# Work package

Every WP in this repo runs the same loop: **Plan → Test → Implement → Review → Verify → Remember → Improve** ([docs/CONSTITUTION.md](../../../docs/CONSTITUTION.md) §4). This skill is that loop as steps, so the owner only names the WP. Follow the steps in order, and **show the owner real command output** at each check.

## Modes
- `wp <ID>`: build the WP and merge it (the default).
- `wp`, with no ID: read `docs/agent/ROADMAP.md` and the `docs/wp/*.md` statuses, propose the next Ready WP whose inputs are merged, and wait for the owner's yes.
- `wp <ID> closeout`: the work is already on `main` without the flow (as happened to E0.2). Run the checks, fill in the Result, update the state. Never rewrite `main`.
- `wp <ID> run <agent>`: a comparison run. Use branch `wp/<ID>-run-<agent>-<n>`, **don't merge** (the owner picks the winner), and write the run record in `docs/agent/devflow/runs/<ID>/<agent>-<n>.md` ([agent-comparison.md](../../../docs/agent/devflow/agent-comparison.md)).

## 1. Read
`AGENTS.md` (the WP checklist), `docs/agent/CURRENT_STATE.md`, the spec `docs/wp/<ID>.md`, the domain folder's `AGENTS.md`, and only the ADRs and conventions the spec links. No spec? Stop and offer to write it from `docs/wp/_template.md`. The owner answers the gaps first.

## 2. Preflight: stop if any check fails
- The spec's Status is `Ready`. If it is `Draft`, say which input is missing.
- Every WP under "Inputs" is merged: its spec says `Done`, or its code is on `main`.
- The working tree is clean, and `main` is up to date with the remote if one exists (`git pull --ff-only`).
- The base tag exists. If not, create it on `main`: `git tag wp/<ID>-base`.
- The tools the spec's precondition names are installed (`make check-tools`).

## 3. Branch
`git switch -c wp/<ID>-<short-slug> wp/<ID>-base` (or the run branch, in comparison mode). Never commit WP code on `main`; the pre-commit hook refuses it.

## 4. Build in the spec's build mode
- **clarify-first:** before writing code, list your open questions and your intended approach in 5 to 10 lines. Wait for the owner's answers, then go on.
- **autonomous-TDD:** turn the acceptance checks into failing tests first, run them and show them red, then implement until green. For anything unclear, take the most conservative reading and add it to the Result's Assumptions. Don't ask.

In both modes:
- Stay inside the spec's domain folder.
- Commit in small steps on the branch, with conventional commits scoped by folder and the WP id in the subject.
- Stop and ask on the constitution §5 stop rules: three failed attempts, a wrong spec, a contract, ADR or critical area that would change, or a non-permissive license.

## 5. Verify
- Run **every** acceptance check in the spec, exactly as written, and show the output.
- Run `make -C <folder> test lint`.
- Run the outside-the-folder diff: `git diff --name-only wp/<ID>-base -- ':!<folder>'`. The only allowed extras are `docs/wp/<ID>.md`, `docs/agent/CURRENT_STATE.md`, `docs/agent/ROADMAP.md` and `docs/agent/devflow/friction-log.md`.
- Do the break-it check when the spec asks for one, or in any critical area: break the named line, show the test going red, restore it.
- Hidden checks are not in the repo. Write "hidden 0/N: pending, owner runs them".

## 6. Review (critical areas: required; elsewhere: when the diff is large)
Review from a **fresh context**. Where the tool has subagents, use one that sees only the diff, the spec and the folder's `AGENTS.md`. Otherwise, tell the owner to open a new session and ask for the review. Fix critical and high findings; record all findings by severity.

## 7. Record
On the branch, fill in the spec's **Result** section: checks n/N with evidence, the break-it check, the review, deviations, assumptions, new dependencies and licenses, what was not verified. Set the Status to `Done` (add "hidden checks pending owner run" if needed). Update `docs/agent/CURRENT_STATE.md` and the WP's line in `docs/agent/ROADMAP.md`. Run `make docs`; it must say "No problems found". Commit.

## 8. Merge
- **Critical area** (the spec's "Critical area" line is not `none`): stop here. Give the owner the Result summary and ask for an OK. Merge only after it.
- **Otherwise:**
  ```bash
  git switch main
  git merge --squash wp/<ID>-<slug>
  git commit -m "<type>(<scope>): <title> (<ID>)"
  ```
  Then `git push` if a remote exists. Keep the WP branch until the owner says to delete it.
- **Comparison run:** never merge. Stop with the run record written.

## 9. Improve and report
- If anything slowed you down or the spec was unclear, add an entry to `docs/agent/devflow/friction-log.md` that names the tool and the model.
- End with five lines:
  1. what was built;
  2. the checks, n/N;
  3. the merge commit (or "waiting for the owner's OK");
  4. what was not verified;
  5. the next Ready WP.
