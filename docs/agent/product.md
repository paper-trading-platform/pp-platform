# Paper-trading platform
<!-- agent-kit 1.7: template product -->

Practise trading on real historical market data with virtual money: replayed prices that update live, charts, and paper market and limit orders, with a portfolio and P&L.

## Problem
Learning to trade with real money is expensive, and most free simulators either show delayed prices without real order mechanics, or hide how fills, slippage and cash reservations work. Students of a distributed-systems course also need a system where streaming, idempotency, consistency of money and fan-out are real problems rather than slides. This platform is both: a usable paper-trading app and a working example of those mechanisms, built and measured with coding agents.

## What it does
Nothing is built yet. The repo holds the skeleton and the docs. Planned capabilities, layer by layer, are in [ROADMAP.md](ROADMAP.md). This list gains a line, with its feature doc, each time a WP ships a capability.

## How it fits
The intended context. Nothing below runs yet; the module map is in [architecture.md](architecture.md).
```mermaid
flowchart LR
  trader[Trader in a browser] --> dash[Dashboard]
  admin[Admin] --> dash
  dash -->|REST| gw[API gateway]
  dash -->|SSE| sg[Stream gateway]
  gw --> auth[Auth]
  gw --> md[Market data API]
  gw --> ledger[Ledger]
  gw --> ing[Ingestion admin]
  files[(Historical tick files)] --> ing
  ing -->|ticks| kafka{{Kafka}}
  kafka --> tw[Tick writer] --> ts[(TimescaleDB)]
  tw --> redis[(Redis latest prices)]
  kafka --> sg
  kafka --> oe[Order engine] -->|fills| ledger
  ledger -->|order events| kafka
```

## Users
### Trader
- Goal, in their own words: "Try strategies on real price moves without risking money, and see exactly what my orders did."
- Context and mindset: a student or hobbyist at a desk. Curious, and checks P&L often.
- How often, on what device: sessions of minutes to an hour, in a desktop browser.

### Admin
- Goal: "Start, pause and speed up a replay for a demo or a class, and see that the system keeps up."
- Context: the owner or a teammate running a demo. Needs control and visible health.

### Course staff (reader of the deliverables)
- Goal: "Understand the architecture and its decisions from the document, diagrams and demo, and see it run."
- Context: reads `docs/` and watches the demo. Never runs the code.

### An agent
- Reads `AGENTS.md` and `docs/CONSTITUTION.md` first, then works one WP in one folder.

## Platforms and access
Local only: a docker-compose stack on each developer's machine (Layer 0 to 4), then a local kind cluster (Layer 5). A GCP deployment (E14b) is design only: described in the final document, not built ([ADR-019](decisions/ADR-019-load-test-in-core-extended-on-paper.md)). There is no public URL.

## Success
- Layer 3: the end-to-end script (E0.8) registers a user, starts a replay, places a market order and checks the portfolio, and it passes on `make up`.
- Money is consistent under concurrency: the overspend suite (E6.12) and the race and restart test (E7.5) pass.
- The graded document, diagrams, decision records and demo (E15) match the running code.
- Every starter WP has at least one recorded agent run with the same fields ([devflow/agent-comparison.md](devflow/agent-comparison.md)).

## Non-goals
- Real money, real brokerage connections or real order routing.
- Financial advice. Any forecast or anomaly panel says "informational only, not financial advice".
- A live market data feed in Core. One live adapter is in the backlog only.
- Mobile apps, public hosting, multi-tenant production operations.
- A learned ML model in this project. The class ML project is separate work.

## Constraints
- Deadline: under two months for Core. Layer 3 is the must-ship line. The cut order is in [the constitution](../CONSTITUTION.md#4-how-work-flows).
- A small team: the owner plus one or two teammates, all working through coding agents.
- No paid services by default. GCP only in E14b, with a budget alert.
- Money logic must be exact (integers or `NUMERIC`, never floats).

Words specific to this project: [glossary.md](glossary.md).
