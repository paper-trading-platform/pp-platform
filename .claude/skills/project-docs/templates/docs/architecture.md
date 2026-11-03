# Architecture
<!-- agent-kit 1.7: template architecture -->

<!-- How the system is put together right now, written so a person new to the code can follow it. Describe shape, data and flows; point to real files instead of copying code. /feature-report updates this whenever a change adds or changes a module, a table or a main flow. -->

## Overview
<!-- One diagram of the main parts and what talks to what, then two or three sentences. -->
```mermaid
flowchart LR
  user[<client>] --> api[<entry point>] --> modules[<modules>] --> db[(<database>)]
  modules --> ext[<external services>]
```

## Layers and dependency direction
<!-- Which layers exist and which way imports may point (e.g. routes -> service -> port <- adapter). What is forbidden and what enforces it. -->

## Modules
<!-- Every module that exists, one line each. Details live in features/<name>.md. -->
| Module | Job | Entry point |
|---|---|---|

## Data model
<!-- Every table or collection, what one row means, and how they relate. The schema/migration files are the source of truth; this is the map. -->
```mermaid
erDiagram
  ENTITY_A ||--o{ ENTITY_B : "has"
```
| Table / collection | One row is | Key fields and relations | Owned by |
|---|---|---|---|

How schema changes ship: <migrations run on deploy / by hand; where they live; expand-then-contract rule>.

## Main flows
<!-- The 3–6 paths that matter most, each as a short numbered sequence across modules (or a sequence diagram). E.g. "A message arrives → …→ reply sent". Link the feature doc for detail. -->

## External services
<!-- Each integration in one line; details in integrations/<service>.md. -->
| Service | Used for | When it fails |
|---|---|---|

## Security model
<!-- Who can reach what, how identity is checked, trust boundaries, accepted risks (link the ADR). -->

## Gotchas
