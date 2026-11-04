# ADR-013: Agents may commit, merge and push; critical-area merges need the owner's OK
<!-- agent-kit 1.7: template adr -->

Status: Accepted · Date: 2026-11-04 · Supersedes [ADR-005](ADR-005-trunk-branching.md)

## Context
ADR-005 set trunk-based branching with no approval gates, but kept merging and pushing as the owner's job. In practice, that makes the owner the bottleneck for every WP, even for green, non-critical work. The owner wants agents to finish the job themselves.

## Options considered
| Option | Pros | Cons |
|---|---|---|
| Agents commit, merge and push everything | fastest | a money or auth bug reaches `main` without a person looking |
| **Agents commit, merge and push; critical-area merges wait for the owner's OK** | fast for most WPs; a person still sees every change to money, identity and fills | the owner stays in the loop for about a third of Core |
| Keep ADR-005 (the owner merges) | full control | the owner is the bottleneck |

## Decision
Everything in ADR-005 stays the same (trunk, `wp/<ID>-…` branches, squash merges, no approval gates), except who may act:
- **Agents may, without asking:**
  - commit on any branch;
  - create local tags, including `wp/<ID>-base`;
  - squash-merge a WP branch into `main`;
  - push branches and `main` to the remote.
- **Merge conditions:**
  - the WP's acceptance checks and the folder's `make test` and `make lint` pass, with the output seen;
  - the WP's Result section is filled in;
  - nothing outside the WP folder changed.

  Once CI exists (E0.6), CI must also be green.
- **Critical-area WPs** (money path, identity and tokens, order-engine fills; see [critical.md](../critical.md)): the agent prepares everything, including the fresh-context review recorded in the Result, then **asks the owner and merges only on their OK**.
- **Still the owner's call:**
  - which run wins an agent comparison;
  - force-pushing or rewriting the history of `main`;
  - deleting remote branches or tags, or pushing tags;
  - deploying, deleting data, and starting long-running services.

## Consequences
The root rules, the constitution (§4, §5), `release.md`, `context.md`, `critical.md`, the WP README and the user guide follow this ADR. Squash-merge commits use the commit style in `release.md`. ADR-005's status is "Superseded by ADR-013"; its other content still holds.

## Revisit if
A merged WP breaks `main` twice, or a critical-area change reaches `main` without the owner's OK.
