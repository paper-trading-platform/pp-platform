# Critical areas
<!-- agent-kit 1.7: template critical -->

Changes that touch an area below follow its extra rules, on top of the normal flow. The first two areas come from the owner's build roadmap ("the money path" is never cut, and E1 is called "security-critical"). The owner confirmed the third on 2026-11-04. No code exists in any of them yet, so no test is listed as guarding them yet.

## Money path
- Where: `trading/ledger/` (E6, E8, E16, E7.F); the money types (E6.3)
- Why it's critical: money. Cash, reservations, fills and positions must never be wrong, duplicated or negative.
- Blast radius: every account's balance and P&L, and the trust in every demo and in the graded result.
- Invariants: money is in fixed-scale integers that always round against the trader ([ADR-010](decisions/ADR-010-money-representation.md)); cash never goes below zero; at most one fill per order; a sell never exceeds owned shares; cash equals the sum of ledger entries; no float anywhere; **every outbox row of an account takes its id (`nextval`) while holding that account's row lock**, so one account's `sequence` values commit in id order (E6.5 does; the stream gateway's per-connection de-duplication relies on it, E5.6; E6.8 to E6.10 must keep it). They move into a feature doc as E6 lands.
- Extra rules for changes:
  - never the tiny lane: always a WP spec with its pitfalls filled in;
  - test first; the break-it check is mandatory for the guarding tests;
  - a fresh-context review before merge, with findings recorded in the WP Result;
  - merged only with the owner's OK ([ADR-013](decisions/ADR-013-agents-commit-merge-push.md));
  - a change to the overspend guard needs an ADR (E6.12 records the first choice).
- Tests that guard it: none yet (to be written in E6.3, E6.4, E6.9, E6.10, E6.12, E7.5 and E16.1).
- Confirmed by the owner: 2026-11-03 (stated in the build roadmap)

## Identity and tokens
- Where: `identity-edge/auth/` (E1), the token and permission checks in `identity-edge/gateway/` (E12.2), ticket consumption in `identity-edge/stream-gateway/` (E5.1)
- Why it's critical: security. It decides who can reach which account and the admin replay controls.
- Blast radius: any user's orders and portfolio, and the admin controls.
- Invariants: checks use permissions from the token's `perms` claim, never role names, and no permission reaches another user's data ([ADR-016](decisions/ADR-016-roles-mapped-to-permissions.md)); passwords hashed with argon2id and never logged; refresh tokens stored hashed and rotated, with reuse rejected; a wrong password and an unknown email look identical; tickets are one-time; admin routes reject trader tokens; ownership is checked on every ledger endpoint.
- Extra rules for changes:
  - never the tiny lane;
  - negative tests for every forbidden action; the break-it check is mandatory;
  - a fresh-context security review before merge;
  - merged only with the owner's OK.
- Tests that guard it: none yet (to be written in E1.2 to E1.6, E5.1, E6.7 and E12.2).
- Confirmed by the owner: 2026-11-03 (stated in the build roadmap)

## Order engine fills
- Where: `trading/order-engine/`, the fill client, book rebuild and race tests only (E7.3, E7.4, E7.5). The book structure (E7.1) and the trigger loop (E7.2) are not critical.
- Why it's critical: money. It triggers ledger fills without a person watching, retries, and races with cancels.
- Blast radius: double or missing fills, which means wrong cash and positions for the affected accounts.
- Invariants: exactly one fill per order; "already filled" counts as success; after a restart, no order is missing and none is phantom; the fill price is decided by the ledger (E6.10), never by the engine.
- Extra rules for changes:
  - never the tiny lane;
  - the break-it check is mandatory for the guarding tests;
  - a fresh-context review before merge;
  - merged only with the owner's OK.
- Tests that guard it: none yet (to be written in E7.3, E7.4 and E7.5).
- Confirmed by the owner: 2026-11-04, scoped to E7.3 to E7.5

## Candidates not confirmed
None.
