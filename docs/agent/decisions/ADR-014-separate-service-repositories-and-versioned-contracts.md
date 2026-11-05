# ADR-014: Separate service repositories with versioned contract releases
<!-- agent-kit 1.7: template adr -->

Status: Superseded by [ADR-015](ADR-015-domain-repos-with-umbrella.md) on repository layout (four domain repos plus an umbrella, not one per service) and on where contracts live (the umbrella, tagged). Its contract-release and conformance rules still hold. · Date: 2026-11-05

## Context

ADR-001 chose one monorepo while the project was being established. The target delivery model is now independently versioned service repositories, so manually copying event schemas into every repository would make contract drift likely. The services use Go, .NET, Python and TypeScript, so a shared language library would also contradict ADR-003’s rule that services share no code.

This ADR supersedes ADR-001 **only for the target product-repository topology**. The current repository remains a monorepo until a future migration WP implements the split; this decision does not claim that separate repositories, releases or CI jobs exist today.

## Options considered

| Option | Pros | Cons |
|---|---|---|
| Keep the product monorepo | One commit can update every service and contract | Does not provide the requested independent service repositories |
| Copy or vendor contracts into each service | Simple initial setup | Each copy can drift; no reliable canonical version |
| Publish shared language libraries | Strong native types | Couples stacks and introduces shared runtime/code dependencies |
| Dedicated contracts repository with immutable release bundles | One language-neutral source, explicit upgrades, fixtures travel with schemas | Requires release tooling and each service must adopt releases deliberately |

## Decision

Create a canonical `pp-trade-contracts` repository as the only source for OpenAPI, JSON Schema, tick-format contracts, fixtures and contract release metadata. It will publish immutable, tagged release bundles. Each service repository pins one release version and uses that bundle for validation and local code generation; no service manually edits a copied contract file.

The source contracts and fixtures are language-neutral. Generated clients, event structs and validation adapters stay inside the consuming service repository, so runtime and business code remain unshared under ADR-003. A breaking contract change creates a new compatible migration path and a new major contract release; additive optional changes use a compatible release. Exact publishing mechanics and CI implementation are deferred to follow-on WPs.

## Consequences

- Contract changes happen in the contracts repository first, then service repositories deliberately upgrade their pinned release.
- A release bundle is the test input for producer and consumer conformance checks; it is not a shared runtime package.
- The future migration must decide where cross-service project documentation and orchestration live, then move the current monorepo folders without losing history.
- Per-service adoption can be staged. A compatibility report records supported contract releases during a migration window instead of requiring every service to move in lockstep.

## Revisit if

The course scope requires atomic, cross-service product commits more often than independently deployable services, or maintaining release bundles costs more than the isolation they provide.
