# Critical area: <Area name>
<!-- agent-kit 1.7: template critical-area -->

<!-- Optional deep file for one entry of critical.md. Only for content with no other home: scenarios, runbook, test matrix, review checklist, incident history, and the path through several features. Invariants stay in features/ and integrations/ and are linked here, never copied. Living doc: keep it true in the same change that changes the area. -->
Entry in the risk map: [critical.md](../critical.md#<anchor>) · Confirmed by the owner: <YYYY-MM-DD>

## The path
<!-- How the critical thing flows through the system, across features and services, as a short chain with real file pointers. E.g. "payment provider webhook (`src/webhooks/payments.ts`) → order service (`src/orders/`) → orders table → invoice email". -->

## Invariants
<!-- Links only: which features/ and integrations/ sections define what must always hold here. -->
- <link to features/<name>.md#…>

## What can go wrong
| Scenario | How we'd notice | What prevents or limits it |
|---|---|---|
| <e.g. the same payment webhook delivered twice> | <an order marked paid twice, two invoices sent> | <idempotency key on the payment id; test `ignores_duplicate_webhook`> |

## Test matrix
<!-- The cases that must always be covered, each mapped to a test. /feature-spec copies the relevant rows into its test plan; /feature-report checks they still exist and still fail when broken. -->
| Case | Test | Break-it verified |
|---|---|---|
| | `<test name or file>` | <date> |

## Review checklist
<!-- What a reviewer must check in any PR touching this area. Short, concrete. -->
- [ ] <e.g. totals stay integers; no float arithmetic introduced>

## Runbook
<!-- When it breaks in production: how to confirm, how to stop the damage, how to repair data, how to verify it's fixed. Exact commands; secret names only. -->

## Incident history
<!-- Newest first; one line each, linking the incident.md. -->
