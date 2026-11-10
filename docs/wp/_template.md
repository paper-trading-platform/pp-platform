# WP <ID>: <title>
Epic <E…>, layer <n>, size <S|M|L>, type <logic|concurrency|sql|security|infra|ui|test|docs|spec>
Status: Draft | Ready | In progress | Done | Dropped (one line why)
Base tag: `wp/<ID>-base` (set when all inputs are merged)
Critical area: <none | money path | identity and tokens | order engine fills (E7.3 to E7.5)> (see docs/agent/critical.md)
Build mode: <clarify-first | autonomous-TDD> (default by type and risk: docs/agent/devflow/working-modes.md; say why if you override it)

<!-- Copy to docs/wp/<ID>.md. The roadmap row (docs/roadmap/build-roadmap.md) is the seed: goal from "Work package", acceptance checks from "Done when", inputs from "Needs". Fill every section; an honest "None" is fine, filler is not. A vague spec measures the spec, not the agent: run it once with the baseline agent and fix what it exposes before any comparison. Delete these comments when done. -->

## Goal
<!-- One sentence. -->

## Domain
<!-- The only folder you may edit. Everything else is read-only. -->
`<folder>/`

## Inputs
<!-- Contracts (exact files in contracts/), sample files, and the WPs that must already be merged, by ID. Nothing unmerged. -->

## Out of scope
<!-- What neighbouring WPs cover, by ID, so the agent does not build it "helpfully". -->

## Acceptance checks
<!-- Each as: command, expected result. Every command runs inside the domain folder. Prefer `make test` targets that name the behaviour. -->
| # | Command | Expected |
|---|---|---|
| 1 | `make test` | all green, includes <named tests> |

## Hidden checks
<!-- Not written here. Kept by the owner outside the repo and run after the agent finishes. Write only how many there are and what kind ("2 property tests, 1 redelivery test"). -->

## Constraints
- Money is never a float.
- Consumers tolerate redelivery.
- No secrets in code or logs.
- Stay inside the domain folder. The diff outside it may contain only this spec, `docs/agent/CURRENT_STATE.md`, `docs/agent/ROADMAP.md` and `docs/agent/devflow/friction-log.md`.
- <stack rules that matter here: link docs/agent/conventions/<stack>.md sections>

## Pitfalls from the design
<!-- The known traps for this WP (from the roadmap, the design, earlier runs and the friction log). Keep the default lines that apply to this WP's type. -->
- **Every type:** list the operations or files the WP needs by name (a spec that says "six calls" without naming them makes each agent guess). A recipe or command the WP cannot run must be marked "not run" in the Result.
- **infra:** run every acceptance check before the first commit. If the WP promises persistence (a volume, a database, a queue), prove it: write a marker, restart, read it back, and check the capture is non-empty before comparing.
- **contracts and APIs (`spec`):** for each endpoint, who can reach it and scoped to whom? A fresh-context review is standard for these WPs.
- **security or CI:** secrets never in logs or tests (build samples at runtime); third-party actions pinned to a commit SHA; least-privilege `permissions`.
- **Windows:** acceptance commands run in Git Bash; give a PowerShell form where a command needs one.

## Result
<!-- Filled in when the WP is merged. Facts only, from real runs. -->
- Merged: <commit or PR>, <date>; run picked: <branch>
- Checks: acceptance <n/N>, hidden <n/N>, build and lint <clean?>, files outside the folder <0?>
- Break-it check (critical areas, key tests): <test → broke what → went red>
- Review: <fresh-context review findings by severity, or "not run">
- Deviations from this spec: <none | what and why>
- Assumptions (autonomous-TDD): <each open question and the option taken, or "none">
- Not verified: <…>
- Comparison runs: <link to docs/agent/devflow/runs/<ID>/ or "single run">
