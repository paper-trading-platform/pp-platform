---
name: pr
description: Commit, push and open a pull request whose description is a full release plan that someone who didn't write the code can execute: problem, solution, tests with evidence, and step-by-step local / staging / secrets / prod-validation / rollback / blast-radius / what-to-watch instructions, built from the actual diff and the repo's docs/agent/release.md. Also writes the staging→main promotion PR (all included PRs, manual steps in order, one rollback plan). Use whenever work is ready to ship and the user says "make a PR", "open a PR", "зроби PR", "відкрий ПР", "ship it", "commit and push", "release plan", "deploy steps", "promote staging to main", or wants an existing PR description written or improved.
---
<!-- agent-kit 1.7: skill pr -->

# Pull request with a release plan

A PR description is read by someone who didn't write the code and who may be the one merging it, watching errors afterwards, and getting the call if production breaks. Its job is to let that person ship it, or undo it, without asking you anything.

Most PR descriptions fail by being generic: "tested locally", "no secrets needed", "deploy and monitor". Every line here must be specific enough to execute: a real command with real variable names, a test case with an observable outcome, a named thing to watch.

## 0. Know the repo

Read the project's `docs/agent/release.md` (path per `AGENTS.md` "Where things are"). It holds the stable facts: base branches, promotion flow, PR language, mandatory first line, checks, environments, secrets locations, rollback, what to watch, the board, and the repo's own "diff → release plan" rows. Don't look those up again every time.

If there is no `release.md`, find the basics (default branch, CI workflows, deploy config), use them, and at the end offer to save them as `release.md` so the next PR doesn't rediscover them.

Also read, when present: the change's `report.md` (tests and evidence), `spec.md` (what was intended), `bug.md` or `incident.md`.

## 1. Read the diff, not the conversation

The conversation remembers intent; the diff remembers what changed.
```bash
git fetch
git diff <base>...HEAD --stat
git diff <base>...HEAD
git status --short
```
Map what you see onto what the plan must contain, using the repo's rows in `release.md` plus these general ones:

| If the diff contains… | The plan must contain… |
|---|---|
| a new or changed env var / config key | its exact name, where it's set per environment, and whether a manual step is needed **before** deploy |
| a secret read from a secret store | which secret, and that it must exist before deploy or the service boots broken |
| a migration or data backfill | whether it runs on deploy or by hand, the exact command, a verification query, and that old code can still read the new data (rollback) |
| a scheduled job (new or changed) | how to trigger it in staging, how to force a run in prod, how to check it ran |
| UI changes | the exact page on staging and what should and shouldn't be visible; a screenshot |
| a change to data already written | what's fixed going forward and what is **not** fixed retroactively |
| a dependency on another PR | which one and whether it's live |
| a widened permission, boundary or public surface | the accepted ADR, and a prod check that the forbidden thing is still refused |
| a new dependency | name, version, license (permissive unless an ADR says otherwise) |

Leave out sections that don't apply. An honest "Secrets: none" is information; "may require config" is not.

If the diff touches an area in `docs/agent/critical.md`, name the area in Solution, make Blast radius and Rollback specific to it, put a prod spot-check for it in Production validation, and leave merging to the owner. Follow any extra rule the entry lists. If the area has `critical/<area>.md`, base Rollback on its runbook and put its review checklist in the PR body for the reviewer to tick.

## 2. Everything the body asserts will be read as verified

| Before asserting… | Check with |
|---|---|
| "tests cover X" / "there are no tests" | run the tests; look for the test files |
| "the env var is already wired" | grep the config files per environment |
| "PR #N is merged / live" | `gh pr view N --json state,mergedAt` |
| "this was the only caller" | search the code |
| "the migration already ran" | query it; don't infer it |

If something matters but you haven't verified it, write it as an open question ("unverified: whether …").

## 3. The template

Use the language the repo's PRs use (`release.md` says; otherwise match recent PRs). The first line links the issue when the repo has a board (`Closes org/repo#N`, or "Relates to" for partial work). If the repo requires an issue and there isn't one, create it first with the project's board skill, after the owner's OK.

```markdown
Closes <org/repo>#<N>.

## Problem
<What breaks or is missing today, for whom, how it was found. The mechanism, not the symptom.>

## Solution
<What changed, as bullets for distinct behaviors. Include what it deliberately does NOT touch.>

## Tests
<What the automated tests now cover, by behavior. From report.md when it exists: the evidence, the break-it checks. Say plainly what isn't covered.>

## Release plan
### 1. Local
<Exact commands, beyond the unit tests, if a manual run is worth doing.>
### 2. Staging
<Numbered steps someone can follow blind: do X → run Y → expect Z.>
### 3. Secrets and config
<Names and where they're set, in order, or "None" and why.>
### 4. Production validation
<What deploys automatically vs. by hand; the spot-check against real data; the failure mode and whether it degrades safely.>
### 5. Rollback
<The exact way back and how long it takes; whether data written meanwhile is compatible with the old version.>
### 6. Blast radius
<Who or what is affected if this is wrong, and how badly.>
### 7. First 30 minutes
<Where to look (error tracker, logs, dashboard) and which signal means "roll back".>
```
Optional, when they apply: **Data impact** (existing records: fixed going forward vs. not retroactively) and **Dependencies** (other PRs, and whether they're live).

Mechanism over symptom in Problem; boundaries in Solution; steps followable blind in Staging; a named failure mode in Production validation. A reviewer acts on these without re-checking.

## 4. Ship it

1. If not on a feature branch, branch from the base in `release.md`: `git checkout -b <type>/<slug> origin/<base>`.
2. `git status` before staging; add files deliberately, never a blind `git add -A`. Nothing secret-shaped (env files, keys, tokens) in the diff.
3. Commit in the repo's style (`release.md`), no attribution trailers.
4. Run the gate from `AGENTS.md` if it hasn't been run on this exact tree.
5. Push and create the PR with the body as a heredoc so formatting survives:
   ```bash
   gh pr create --base <base> --title "<subject>" --body "$(cat <<'EOF'
   …
   EOF
   )"
   ```
   When the user asked only for a description or a draft, show the body and stop before pushing.
6. If the repo has a board, update the linked issue's status as `release.md` says (usually Code review), via the project's board skill.
7. Report the PR URL and which checks are running. Don't claim they passed until they have. Merging is the owner's call unless they asked you to merge.

## Promotion mode (staging → main, or any release PR)

Use when the user asks to promote, release, or "open the Staging PR".

1. List what's included: `git log origin/<prod-branch>..origin/<staging-branch> --oneline --merges` and the merged PRs (`gh pr list --base <staging> --state merged --search "merged:>=<last-release-date>"`), and read each PR's release plan.
2. Merge them into one plan, ordered the way it must be executed: secrets and config that must exist first → deploy → manual migrations and jobs → validations. Call out anything that must happen in a specific order or within a time window.
3. One combined rollback plan, noting anything that can't be rolled back (a migration that dropped data, a message already sent).
4. Blast radius and first-30-minutes for the release as a whole.
5. Body: a table of included PRs (number, title, risk), then the merged plan. Title as `release.md` says (e.g. "Staging").
6. Follow `release.md` gotchas strictly (e.g. never `--delete-branch` on a PR whose head is the shared staging branch).

## Secrets hygiene

Never paste a secret value into the PR, the chat or a printed command. Name the variable and where it lives. If a value has been exposed, say so and recommend rotating it.
