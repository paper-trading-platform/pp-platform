# Integration: <Service name>
<!-- agent-kit 1.7: template integration -->

<!-- One file per external service the project talks to (a payment or bank API, a messaging bot API, a spreadsheet, a delivery service, an error tracker, an LLM provider…). Living doc: what is true now. Point at real files; never paste secret values or full API responses. Written by /adopt-project or /feature-spec, kept true by /feature-report. -->
<What we use it for, in one or two sentences, and which features depend on it.>

## Access
- Auth method: <API token / OAuth / webhook secret / service account>
- Secrets: <variable names and where they live (Secret Manager, server env file); never values>
- Account and owner: <whose account, where it's managed, who can rotate keys>
- Environments: <sandbox vs production; which one staging uses>

## What we call
| Endpoint / method | Used for | Our code |
|---|---|---|
| | | `<file>` |

## Incoming
<Webhooks or callbacks: URL, how they're verified, retries, idempotency. Or "None".>

## Limits
<Rate limits, quotas, pagination, payload sizes, time windows (e.g. "statements: max 31 days per request, 1 request per 60 s per token").>

## When it fails
<Timeouts, errors, outages: what our code does (retry, back off, skip, fall back) and what the user sees. Whether a failure can lose or duplicate data.>

## Data mapping
<How their fields map to ours, units and currencies, time zones, IDs we store. Pointers to the mapping code.>

## Testing
<Sandbox, recorded fixtures, fakes; how to test the failure path (see testing.md "external service" row).>

## Gotchas
<!-- Surprises, one line each, added when they bite. -->

## Links
<Official docs, changelog, status page.>
