# Release
<!-- agent-kit 1.7: template release -->

There is no deployed environment. "Release" means merging a WP into `main` and keeping `main` runnable. A layer milestone is a tag on `main`.

## Branches and PRs
- Hosting: GitHub organization paper-trading-platform, five private repos, team core (write). See [context.md](context.md#github).
- Five repos ([ADR-015](decisions/ADR-015-domain-repos-with-umbrella.md)), each trunk-based ([ADR-005](decisions/ADR-005-trunk-branching.md)): `main` is the only long-lived branch in each, and always runnable. A WP's branch, tags and merge live in the repo that owns its folder. Its spec, Result and the state docs live in the umbrella.
- WP branches: `wp/<ID>-<slug>` (for example `wp/E6.3-money`). Comparison runs: `wp/<ID>-run-<agent>-<n>` (for example `wp/E6.3-run-codex-1`). Only the picked run merges. The others are kept until the comparison record is written, then deleted locally.
- Base tags: `wp/<ID>-base` on `main` of the WP's repo once the inputs are merged. The umbrella gets the same tag on a commit that updates `repos.lock.json` (`make lock`), so the whole system at that point can be restored (`make checkout-lock`). Layer tags `layer-<n>` work the same way. Contract releases are umbrella git tags named contracts/vX.Y.Z.
- **No human approval is required** to merge. The bar is green checks plus a complete WP Result section. **Agents may merge and push** ([ADR-013](decisions/ADR-013-agents-commit-merge-push.md)), except that a critical-area WP merges only with the owner's OK. Never force-push or rewrite `main`.
- Merge style: squash merge, one commit per WP on `main`, with the WP id in the subject.

## Commit style
Conventional commits, scoped by folder: `feat(ledger): market order flow (E6.5)`, `test(tick-writer): replay integration test (E3.6)`, `docs(devflow): friction entry on vague WP checks`. The body says why, and what it deliberately leaves alone.

## PR description
English. The first line is `WP <ID>: <title>` with a link to `docs/wp/<ID>.md`. Sections: what changed, the evidence (check output), files outside the folder (should be none), what was not verified, and comparison runs if any. The agent-kit `/pr` skill writes the rest. Its staging and prod sections are "not applicable" here.

## Checks
Planned in E0.6 (GitHub Actions): a path-filtered workflow per folder (build, test, lint for that folder only), contract lint on any change to `contracts/`, and a failing build on a broken schema. Until E0.6 is merged, the person merging runs `make -C <folder> test` and records the result in the WP Result.

## Environments and deploy
| Env | URL | Deploys from | How |
|---|---|---|---|
| local compose | localhost (ports in E0.4) | the working tree | `make up` |
| local kind | localhost (E14a) | `main` | `make k8s-up` (E14a.6) |
| GCP (design only, [ADR-019](decisions/ADR-019-load-test-in-core-extended-on-paper.md)) | — | — | not built; E14b is described in the final document |

## Secrets
Local `.env` files only, untracked. Each service's `.env.example` lists the variable names. The admin seed credentials (E1.1) and the JWT signing keys (E1.4) are the first secrets, and their names get listed here when those WPs land.

## Rollback
`git revert` of the WP's squash commit on `main`. Migrations are expand-then-contract, so a revert never meets a schema it can't read. Local databases can be recreated from compose volumes.

## Watching a release
Not applicable until E13.2 (metrics dashboard). After a merge, run `make up` and the E0.8 script once Layer 3 exists.

## Diff → release plan
| If the diff contains… | The PR must contain… |
|---|---|
| a change under `contracts/` | the consumer WPs affected, and confirmation that they are not yet merged against the old shape |
| a new env var | its name in the service's `.env.example`, and a note in this file's Secrets section if it is a secret |
| a migration | proof that it ran on a real database, and that a second run is harmless |
| a change in a critical area | the break-it check result and the fresh-context review findings |
| a new dependency | its license |

## Board
No board. Status lives in [ROADMAP.md](ROADMAP.md) and in each WP spec's status line.

## Gotchas
