# ADR-003: Services share no code; contracts are the only shared artifact
<!-- agent-kit 1.7: template adr -->

Status: Accepted · Date: 2026-11-03

## Context
Several services need similar plumbing: JWT verification and ProblemDetails in .NET, and a Kafka consumer harness and integer money in Go. A shared library would remove the duplication. It would also couple the services, break the "one WP, one folder" rule, and make agent comparison runs depend on each other.

## Options considered
| Option | Pros | Cons |
|---|---|---|
| Shared `libs/dotnet` and `libs/go` for plumbing | less duplication | a lib change touches every service; WPs cross folders; versioning overhead |
| No shared code | full isolation per WP and per service; simple builds | duplicated plumbing |
| Extract on the second copy | duplication stays bounded | a judgement call each time |

## Decision
No shared code between folders. The only shared artifact is `contracts/` (OpenAPI, JSON Schema, the tick format). Every folder reads it, and none imports it as code. Each service implements its own plumbing. Clients and types generated from `contracts/` are generated inside the consuming folder.

## Consequences
- Duplicated plumbing is expected, and it is not a review finding.
- Each service that needs money types has its own (the ledger's E6.3, the Go services' own int64 helpers). Their scales come from `contracts/`, so they agree.

## Revisit if
The same bug has to be fixed in three or more services, or a duplicated security check drifts between services.
