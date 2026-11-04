# ADR-010: Money as fixed-scale integers: price and quantity at 8 decimals, cash in micro-USD, rounding against the trader
<!-- agent-kit 1.7: template adr -->

Status: Accepted · Date: 2026-11-04

## Context
Money is never a float (constitution §2). E6.3 needs concrete scales and rounding rules, and the tick format (E0.2), the ledger schema (E6.1), the order flows (E6.5, E6.8, E6.10) and P&L (E8) must all agree with them. The data is Binance crypto: prices with 8 decimals, and fractional quantities (0.001 BTC). A price times a quantity at 8 decimals each has 16 decimals, so every fill needs exactly one, well-defined rounding.

## Options considered
| Option | Pros | Cons |
|---|---|---|
| Cash in cents (2 decimals) | natural to display | coarse for small crypto fills; up to 1 cent of error per fill |
| **Cash in micro-USD (6 decimals)** | fine-grained; common in crypto ledgers; still fits `long` (about 9.2 trillion USD) | balances show 6 decimals unless formatted |
| Cash at 8 decimals | the same scale as price | odd balances; no fewer roundings |
| Rounding half-even or half-up | statistically neutral | can favour the trader by a unit, so the house can lose |
| **Rounding against the trader** | the house never loses a unit; simple to state and test | a bias of at most one unit per fill, always against the trader |
| `System.decimal` inside the types | easy arithmetic | the scale must be re-enforced after every operation; maps less directly to `bigint` |
| **`long` with `Int128` intermediates, checked** | exact, deterministic, maps to `bigint` | multiplication needs care (it is done in one place) |

## Decision
- **Price:** `long`, scale 8 (1 unit = 0.00000001 USD), always > 0.
- **Quantity:** `long`, scale 8, never negative. Order quantities are > 0. The direction comes from the side, not from a sign.
- **Money (cash):** `long` micro-USD, scale 6, signed (ledger entries debit and credit). Whether a balance may be negative is decided by the schema (E6.1), not by the type.
- **Notional = price × quantity**, computed in `Int128` and brought to micro-USD by dividing by 10^10. A **buy rounds up** (the trader pays at least the exact value). A **sell rounds down** (the trader receives at most the exact value).
- **Slippage** is in whole basis points, from 0 to 9,999. A buy's execution price is price × (10,000 + bps) / 10,000, rounded **up**. A sell's is price × (10,000 − bps) / 10,000, rounded **down**. The result must stay > 0.
- **Overflow** never wraps: all arithmetic is checked and throws.
- The same scales apply on the wire and in the tick format: E0.2 and E0.5 adopt them.

## Consequences
- E6.3 implements this once, in the ledger's `Domain/Money` folder. Other services that need money arithmetic implement the same rules from this ADR (ADR-003: no shared code), and their tests use the E6.3 example table.
- Database columns are `bigint` in these scales (E6.1).
- The dashboard formats integers for display only (E11).

## Revisit if
An instrument needs more than 8 price decimals, or any balance approaches the `long` range.
