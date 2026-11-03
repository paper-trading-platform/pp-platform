# Spec: <change title>
<!-- agent-kit 1.7: template spec -->

Status: Draft | Approved | In progress | Done | Dropped · Date: <YYYY-MM-DD> · Lane: normal | big · Brief: ./brief.md · Issue: <org/repo#N or none>
<!-- The tech plan. Written by /feature-spec (or /plan) after reading the brief, the relevant features/ docs, architecture.md, conventions.md, testing.md and the actual code. Only the owner moves it to Approved. Write for two readers: the implementer, who needs precision, and the owner, who needs to understand the design and its trade-offs. Define every term the glossary doesn't have. -->

## In short
<!-- 3–5 plain sentences for the owner: what will exist after this change, how it works in principle, and the one trade-off worth knowing. No jargon without a definition. -->

## Technical decisions
<!-- The real choices this change makes, each with options and a recommendation. The owner decides, or says "you decide" — record which. Small choices that don't matter later don't belong here. -->
| Decision | Options | Recommended, and why | Owner's choice |
|---|---|---|---|
| <e.g. how notifications are sent> | <inline during the request / outbox table + worker / external queue> | <outbox: survives provider outages, no new service to run> | <pending / chosen / delegated> |

## Design
<!-- How it will work, at the level of components and data. -->
- **Components:** <new or changed component>: <its job> (`<path>`)
- **Data:** <new or changed tables/collections and fields; what one row means; migration on deploy or by hand; can the old version still read the new data?>
- **Flow:**
```mermaid
sequenceDiagram
  participant A as <actor>
  participant S as <service>
  A->>S: <request>
  S-->>A: <response>
```
- **States:** <lifecycle and transitions, when there is one>
- **Interfaces:** <API routes, events, CLI commands; request/response by reference to the type or schema file; error cases>
- **Config and secrets:** <new variable name, required or optional, default, where the real value lives>
- **Dependencies:** <new package, version, license (must be permissive unless approved)>
- **New terms:** <term: definition> <!-- also added to glossary.md by the change -->
- **Mockups:** <link or docs/design/mockups/<slug>/ · approved <YYYY-MM-DD> | not needed: <why>> <!-- only for changes that add or reshape screens; made with /design mockup -->

## Invariants and boundaries
<!-- Rules that must still hold after this change (from features/<name>.md, critical.md and AGENTS.md). If this change crosses a security boundary, an architectural rule, or an accepted ADR, propose a new ADR instead of changing it quietly. -->

## Threat check
<!-- Only when the change touches auth, permissions, file paths, money, personal data, or user input reaching a shell/DB/HTML. Who could misuse it, how, and what stops them. Otherwise: "Not applicable: <reason>". -->

## Risks and failure modes
<!-- What can break, for whom, and whether it fails safe. External service down? Bad data? Partial write? -->

## Test plan
<!-- Built from testing.md's table, one row per behavior that matters, mapped to the brief's "Done when". -->
| Behavior | Test kind | Observable outcome | Covers "done when" |
|---|---|---|---|
| | unit / integration / e2e / manual | | |

## Tasks
<!-- Small, ordered, each independently verifiable, tests alongside the code. Include updating the living docs (feature "How it works", architecture data model and flows, glossary) as a task. -->
- [ ] <task>

## Needs from the owner
<!-- Decisions still open (technical decisions above first), approvals, accounts, sudo commands, secrets to create. Or "None". -->
