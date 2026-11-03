---
name: incident
description: Handle a production problem in two phases: first help stop the damage (identify the bad change, roll back or switch off using the repo's release.md, with the owner's OK), then write a blameless postmortem (changes/<date>-<slug>/incident.md) whose core is "what would have caught it", turned into concrete changes to testing.md, release.md, CI or alerts so the same class of failure can't reach production again. Use whenever the user says prod is broken or was broken: "prod is down", "users see errors", "money numbers are wrong", "the cron didn't run", "we broke something after deploy", "write a postmortem", "what went wrong with yesterday's release".
---
<!-- agent-kit 1.7: skill incident -->

# Incident

Two jobs, in this order: **stop the damage**, then **make the safety net tighter**. The story of what happened matters only as far as it leads to the second.

Read `../project-docs/SKILL.md` and the template `templates/changes/incident.md`. In the project: `AGENTS.md`, `release.md` (rollback, watching, environments), `testing.md`.

## Phase 1: stop the damage (when it's still happening)

1. Establish facts fast: what's broken, for whom, since when. Check the error tracker, logs and recent deploys (`release.md` "Watching a release"; `git log` / merged PRs around the start time).
2. Find the most likely trigger: usually the last deploy or config change before the first error.
3. Propose the fastest safe mitigation, in order of preference: roll back to the previous version (exact command from `release.md`), turn off a feature flag, disable a job, revert a config value. Say what each costs (e.g. data written by the new version and whether the old version can read it).
4. Act only with the owner's explicit OK for that action; rollbacks and prod config changes are theirs to approve. Then verify the symptom is gone using the same signal that showed it.
5. Write the first timeline lines while they're fresh (times with time zone).

Don't attempt the real fix under pressure; once things are stable, do it with the `bugfix` skill.

## Phase 2: postmortem

Write `docs/agent/changes/<YYYY-MM-DD>-<slug>/incident.md` from the template. Blameless: describe systems and gates, not people.

- **Impact**: who, what, how many, which data.
- **Timeline** from facts (deploy times, log timestamps, alerts, messages), not memory.
- **Detection**: how it was noticed and how long that took. A user noticing first is itself a finding.
- **Root cause**: the mechanism, with file references (link the `bug.md` of the fix if there is one).
- **Why it reached production**: the gate that should have stopped it, and why it didn't: no test for this case, a test that couldn't fail, staging differing from prod, a check not required, a manual step skipped, no alert.
- **Fix**: mitigation and permanent fix (PR links).
- **Data repair**: corrected, not corrected, how to verify.
- **What would have caught it**: the core. Each action names the exact place it changes and is tracked:
  - a new row in `testing.md`'s "what each kind of change requires" table, or a missing test written;
  - a new row in `release.md`'s "diff → release plan" table, a staging gap fixed, a rollback step clarified;
  - a CI check made required, an alert added;
  - a Gotcha in the doc where the next person will look;
  - the area involved added to `critical.md` (proposed to the owner; if it's already listed, tighten its extra rules);
  - the area's `critical/<area>.md` created or updated: a line in Incident history, the scenario that happened, the test that now guards it in the test matrix, and the steps that worked in the Runbook. After an incident, an area always gets its own file.

In phase 1, if the broken area has a `critical/<area>.md`, follow its runbook first.

Make the doc changes in the same pass where they're doc-only. Anything needing code or infrastructure becomes an issue (via the project's board skill, after the owner's OK) and is listed with its link. Status: `Resolved` when the fix is live, `Actions done` when every action is done.

Finish with a short summary: impact, root cause in one sentence, and the actions with where each one lives.
