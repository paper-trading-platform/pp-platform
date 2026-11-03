# ADR-007: Dev-flow improvements go through a friction log into the owner's agent-kit branch; ECC is cherry-picked, not installed
<!-- agent-kit 1.7: template adr -->

Status: Accepted · Date: 2026-11-03

## Context
Improving how we build with agents is a project goal, and the owner contributes to agent-kit. ECC holds many ideas (evals, reviewer agents, language rules, learning loops). Installing all of it (300+ skills) would bloat the context, overlap with agent-kit (both have a /plan), and make agent comparisons less clean.

## Options considered
| Option | Pros | Cons |
|---|---|---|
| Friction log → triage → experiment here → promote into agent-kit on `marco/main`; ECC cherry-picked | measured; the owner stays in control; clean comparisons | slower than installing things |
| Agents edit the kit directly | fast | unreviewed kit changes reach the team |
| Install ECC wholesale | everything available at once | context noise; overlapping workflows; confounded comparisons |

## Decision
Agents log friction in [devflow/friction-log.md](../devflow/friction-log.md). The owner triages at the end of each layer, or once five entries are open. Accepted fixes are tried in this project first, and measured when possible. Fixes that are general move into agent-kit on the local branch `marco/main`, and the owner upstreams them to `illiakos/agent-kit` by PR when they decide to. The project's in-repo kit copy is installed from `marco/main`. ECC ideas are tracked in [devflow/ecc-backlog.md](../devflow/ecc-backlog.md) and ported piece by piece with attribution (ECC is MIT-licensed).

## Consequences
No ECC plugin in this project. Agents never edit `agent-kit/` or `ECC/` from a project session.

## Revisit if
The loop produces no promoted improvement by the end of Layer 2, or triage keeps getting skipped.
