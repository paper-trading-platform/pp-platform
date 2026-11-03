# Release
<!-- agent-kit 1.7: template release -->

<!-- Everything /pr needs to write a release plan someone else can execute without asking. Stable facts only; verify each one before writing it. This is the "Repo facts" half of the owner's release-pr skill, moved into the repo. -->

## Branches and PRs
<!-- Base branch for features, how prod is promoted (e.g. feature -> staging, then a staging -> main promotion PR), naming, merge rules, things never to do (e.g. never --delete-branch on the promotion PR). -->

## Commit style
<!-- e.g. conventional commits with scope; one change per commit; body says why and what it deliberately leaves alone. -->

## PR description
<!-- Language of PR bodies, mandatory first line (e.g. "Closes org/repo#N"), template sections. -->

## Checks
<!-- What runs on a PR (CI jobs by name) and what must be run locally because nothing runs it. -->

## Environments and deploy
| Env | URL | Deploys from | How |
|---|---|---|---|
| staging | | | |
| prod | | | |
<!-- What is automatic vs manual (migrations, crons, cache warmups). Differences between staging and prod that can hide bugs (no scheduler on staging, shared spreadsheet, read-only creds…). -->

## Secrets
<!-- Where secrets live (Secret Manager, env file on the server…), which must exist before deploy. Names only, never values. -->

## Rollback
<!-- The exact, tested way back, e.g. route traffic back to the previous container revision, or `git revert` + redeploy. How long it takes. Migrations must stay backward-compatible (expand, then contract in a later release) so a rollback never meets a schema it can't read. -->

## Watching a release
<!-- Where to look in the first 30 minutes: Sentry project and filters, logs, dashboards, the key numbers that should move or stay flat. -->

## Diff → release plan
<!-- Project-specific mapping: if the diff contains X, the PR must say Y. Start with these and add rows when something bites. -->
| If the diff contains… | The release plan must contain… |
|---|---|
| a new or changed env var | its exact name, where it is set, and whether a manual step is needed before deploy |
| a migration | an explicit manual step (if it does not run on deploy) and a verification query |
| a new or changed scheduled job | how to trigger it on staging and force a run on prod |
| UI changes | the page to open on staging and what should (and should not) be visible; a screenshot |
| a change to data already written | what is fixed going forward and what is not fixed retroactively |
| a dependency on another PR | which one, and whether it is live |

## Board
<!-- If the project uses a board: where it is, required fields, status flow (In progress -> Code review -> Demo/Testing -> Done), who closes issues and when. Or "No board." -->

## Gotchas
