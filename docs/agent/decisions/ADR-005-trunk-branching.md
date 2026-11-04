# ADR-005: Trunk-based branches per WP, no required approvals
<!-- agent-kit 1.7: template adr -->

Status: Superseded by [ADR-013](ADR-013-agents-commit-merge-push.md) (who may merge and push; everything else here still holds) · Date: 2026-11-03

## Context
A small team, a short timeline, and an agent-comparison protocol that needs a frozen base per WP and isolated runs. The owner owns most of the system and does not want approval gates.

## Options considered
| Option | Pros | Cons |
|---|---|---|
| Trunk: `main` plus `wp/<ID>-…` branches, squash merge | simple; matches the protocol's base tags | `main` must stay green |
| `main` plus `develop` | a buffer before main | extra merges; base tags become ambiguous |
| Required reviews | a second pair of eyes | blocks an owner who works mostly alone |

## Decision
`main` is the only long-lived branch, and it is always runnable. WPs use `wp/<ID>-<slug>`. Comparison runs use `wp/<ID>-run-<agent>-<n>`, starting from the tag `wp/<ID>-base`. Squash merge, one commit per WP. No human approval is required: the bar is green checks plus a complete WP Result section. Critical-area WPs get a fresh-context review (by an agent or a person), recorded in the Result; it does not block as an approval would. Hosted on GitHub with Actions (the owner adds the remote).

## Consequences
Agents never merge or push; the owner does. Branch protection, if any, enforces only status checks.

## Revisit if
A teammate's merge breaks `main` twice, or the team grows past three people.
