# ADR-018: Administration is Core
<!-- agent-kit 1.7: template adr -->

Status: Accepted (owner: "administration is a core feature", 2026-11-29; decisions D1 to D3 on 2026-12-08) · Date: 2026-12-13

## Context
The design and the build plan placed most of administration outside Core:
- **Replay control:** the API (E2.5) is Core and built, and the gateway enforces `replay:control` (E12.2). The screen is E11b.1, Extended, and ingestion's own permission check (E2.7) had no spec.
- **Ban and unban users** (requirement 1.6) and **disable and enable an instrument** (requirement 2.4) are in the Backlog of the build roadmap.
- **Permissions:** ADR-016 reserves `users:manage` and `instruments:manage` but does not issue them.

On 2026-11-29 the owner said administration is a core feature. The project did not drift from its design: the design itself put admin outside Core, and the owner now wants it inside. Groundwork exists:
- `users.status` (`active` or `banned`); login, refresh, `GET /me` and the stream ticket already refuse a user who is not `active`;
- `instruments.status` (`active` or `disabled`) in market data;
- the ledger's `instrument-disabled` error code in the contract.

## Options considered
| Option | Pros | Cons |
|---|---|---|
| **Admin into Core as its own epic, right after Layer 3 (replay, ban) and with Layer 4 (instrument disable, ledger effects)** | Layer 3 stays the must-ship line; the security-heavy parts (permissions, ban) come first; the money-path part waits for the limit-order work it touches | adds about eight WPs to Core before Layer 5 |
| Admin as part of Layer 3 | admin ships with the first complete app | delays the must-ship line; Layer 3 was nearly done |
| Keep admin Extended | no change to the plan | contradicts the owner's statement |

## Decision
1. **Administration is Core.** It is a new epic, **E17 Administration**, in the build roadmap. It contains:
   - the replay screen, moved from E11b.1;
   - ban and unban;
   - instrument disable and enable;
   - the permissions that make them work.

   ADR-016's reserved permissions `users:manage` and `instruments:manage` are issued to the `admin` role (E17.2, E17.4). Checks stay permission-based, never role names.
2. **How the ledger learns that an instrument is disabled (D1 = a).** market-data-api publishes the status change on Kafka, and the ledger keeps a local copy and refuses new orders for a disabled instrument with `instrument-disabled`. The order path makes no synchronous call to market-data-api.
3. **What a ban does to the money side (D2).** At first, nothing in the ledger. A banned user can't log in, refresh or open a stream, and their last access token runs out within 15 minutes, a lag ADR-016 already accepts. Open limit orders stay. A `UserBanned` event and an account freeze (open orders cancelled, reservations released) come after Layer 4, as their own WPs.
4. **Where admin sits in the layer order (D3).**
   - Right after Layer 3: the contract (E17.1), auth (E17.2), the gateway (E17.3), ingestion's own check (E2.7, formerly UF-5) and the replay screen (E17.6).
   - With Layer 4: instrument disable in market data (E17.4), the ledger's refusal (E17.5) and the user and instrument screens (E17.7).
5. **Cut order.** Admin is not cut before the Extended epics. If time runs short, the cut order becomes:
   1. E7 (fall back to E7.F);
   2. E14a;
   3. the Layer 4 half of E17 (E17.4, E17.5, E17.7);
   4. the Extended epics.

   The Layer 3 half of E17 is never cut: E17.1 to E17.3, E2.7 and E17.6.

## Consequences
- **The build roadmap changes:**
  - it gains E17 (between E15 and the Extended epics);
  - E11b.1 moves into it as E17.6;
  - the Backlog rows "Ban and unban users" and "Disable and enable an instrument" move into it;
  - the layer table names E17 in Layers 3 and 4.
- **`CONSTITUTION.md`, `ROADMAP.md` and the build roadmap state the new cut order.**
- **Contract changes come first and are their own WP (E17.1):**
  - admin user list, ban and unban;
  - instrument disable and enable;
  - the instrument-status event (D1 = a).

  No `UserBanned` event yet (D2).
- **Critical areas:** E17.2 (auth) and E17.3 (gateway) are in "identity and tokens"; E17.5 (ledger) is in the money path. They follow those areas' rules.
- **Still open, not part of this decision:** whether the cash journal plus fills counts as the "double entry" the Project Guide asks for (D4 in the owner's urgent-fixes list). It needs its own answer.
- **Not verified:** whether the course requirements say anything about admin features. The requirements document is not in the repo yet.
