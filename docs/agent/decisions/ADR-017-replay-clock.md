# ADR-017: Market data runs on the replay clock, not the wall clock
<!-- agent-kit 1.7: template adr -->

Status: Accepted (owner, 2026-11-10, during Layer 1 planning) · Date: 2026-11-10

## Context
The product replays history ([product](../product.md)): a dataset from, say, 2025 is played into `ticks` at 1x to 100x. The tick file (E0.2) and the `Tick` event (E0.3) carry the original `ts_us` / `tsUs`, and E0.5 already says day change is computed "on the replay clock, not the wall clock".

Several planned behaviours were written as if ticks happened now:
- E3.1: compression after 7 days and retention at 90 days. Both are measured against the database's `now()`, so a 2025 dataset would be compressed or dropped as soon as it is written.
- Continuous-aggregate refresh policies use windows relative to `now()`, so historical buckets may never be materialized.
- The bars contract: `to` "defaults to now", and the read-models README says `final` is false when "the bucket end is later than their current time".

## Options considered
| Option | Pros | Cons |
|---|---|---|
| **Replay clock: keep historical timestamps; "now" for market data is the latest ingested tick time** | matches E0.2, E0.3 and E0.5 as written; a replay is reproducible; bars contain exactly the data of their interval at any speed | wall-clock policies (retention, compression, refresh windows) must be switched off or rewritten; "now" must be defined |
| Shift to wall clock: ingestion rewrites `tsUs` so the replay starts at the current time | retention, compression and `now()` work unchanged | at speeds above 1x ticks either run into the future or bars are squeezed (a 1-minute bar holds 10 minutes of data at 10x); E0.5's wording changes; replays are not reproducible |

## Decision
1. **Ticks keep their dataset timestamps** end to end: file, event, database row, latest-price key. Ingestion never rewrites `tsUs` or `seq`.
2. **The replay clock of a symbol** is the `tsUs` of its latest tick, as published in the latest-price key `price:latest:<SYMBOL>` (ADR-008). It is what "now" means for that symbol in every market-data read:
   - a bar is `final: false` when its bucket end is later than the symbol's replay clock;
   - when `to` is omitted, the bars endpoint uses the bucket after the one holding the symbol's replay clock, so the newest bar (possibly open) is included;
   - day change uses the UTC day of the replay clock (already in E0.5).
   A symbol with no latest-price key has no replay clock: all its bars are final and the default `to` is the end of its last bar.
3. **No wall-clock data policies by default.** Locally, the ticks hypertable has no retention policy and no compression policy. Both are optional, switched on by configuration, and documented as wall-clock based (the policies themselves are still created by migrations in a disabled or configurable state, so E3.1 proves they work). Continuous aggregates are refreshed over the range that was written to, not a window relative to `now()`.
4. **Contract wording follows.** The bars `to` default and the read-models `final` rule are reworded to "the symbol's replay clock" in the contract WP E0.14, released with it. No schema changes.

## Consequences
- E3.1 changes from its roadmap row: retention and compression are configurable and off locally; the aggregate refresh covers historical ranges. A test proves a tick from more than 90 days ago is stored, aggregated and not dropped.
- E4.4 and E11.3 use the replay clock for `final`, the default `to`, and the chart's "live" last bar.
- E10.1 (Extended, `market-clock` topic) is the cross-service form of the same clock. Nothing in Layer 1 depends on it.
- Running several datasets one after another can move a symbol's replay clock backwards (an older dataset after a newer one). The latest-price key only moves forward (ADR-008), so an older replay will not show live updates for that symbol. Layer 1 accepts this: reset with `make -C deploy nuke` or replay datasets in time order. It is written down in E2.5 and E0.15.
- The roadmap rows for E3.1 and E4.4 keep their wording; this ADR wins where they differ (as the build roadmap's header says for decisions).
