# ADR-009: Two build modes per WP (clarify-first, autonomous-TDD), defaulted by risk
<!-- agent-kit 1.7: template adr -->

Status: Accepted · Date: 2026-11-04

## Context
agent-kit asks the owner before building, and ECC's agentic TDD builds on its own with tests first. Both are useful. A single mode for all WPs either costs too much owner time on well-specified logic, or lets an agent guess wrongly on critical or taste-driven work.

## Options considered
| Option | Pros | Cons |
|---|---|---|
| A field on each WP spec, with defaults by risk and type | the right mode per WP; visible and comparable | one more field to fill in |
| One project default, overridden per WP | simple | the default is wrong for half the WPs |
| Chosen per session | flexible | invisible in the spec; runs aren't comparable |

## Decision
Every WP spec carries `Build mode: clarify-first | autonomous-TDD`. The defaults: critical areas, infra, UI, docs and spec WPs use clarify-first; other logic, SQL, concurrency and test WPs use autonomous-TDD. Critical areas are also test-first. In autonomous-TDD the agent records its assumptions in the WP Result instead of asking. The constitution's stopping rules apply in both modes. Details: [devflow/working-modes.md](../devflow/working-modes.md). The optional ponytail tool is per person, off by default, and documented in the same file. It is not part of this decision's enforcement.

## Consequences
The WP template gains the field. The run record names the mode. The two modes are compared on the same WP.

## Revisit if
Autonomous-TDD runs keep needing rework for wrong assumptions, or clarify-first runs keep asking questions the spec already answered.
