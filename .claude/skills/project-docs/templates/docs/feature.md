# <Feature>
<!-- agent-kit 1.7: template feature -->

<!-- LIVING doc: only what is true now. Rewritten by /feature-report when a change finishes. No plans (those are Draft specs in changes/), no copied code, JSON or field lists that the code already defines (point at the file instead). It has two halves: "How it works" explains the design so a person can understand it, and "Invariants" records the rules you can't read off the code. -->
<2–3 sentences: what this feature does today and who it serves.>

## How it works
<!-- Explain the design to someone who hasn't read the code: a short narrative of what happens, in order, from the trigger to the result. Then the pieces. Define any term the glossary doesn't have. Keep it at the level of components and data, not functions and lines. -->
<Narrative: when X happens, Y does Z, then …>

```mermaid
flowchart LR
  trigger[<trigger>] --> component[<component>] --> store[(<table>)] --> result[<result>]
```

- **Components:** <name>: <its job> (`<path>`) · …
- **Data it owns:** <table/collection>: <what one row means>, key fields and how they change. <!-- Not every column: what a reader needs to follow the flow. The schema file is the source of truth. -->
- **States:** <e.g. pending → sending → sent | failed, and what moves a row between them> <!-- Only when the feature has a lifecycle. -->

## Invariants
<!-- The agreements you can't read off the code, each with its reason. These age well.
Good: "Uploads never overwrite: a name clash becomes `name (1).ext`, because the share sheet can send the same photo twice and silently losing one is worse than a duplicate."
Bad:  "UploadService has a method uploadFile(path, data)." -->

## Boundaries
<!-- What this feature deliberately does not do, and what it must never be allowed to depend on. -->

## Where to look
<!-- A reading path: the order in which to open files to understand the feature. -->
1. Entry point: `<path>`
2. Core logic: `<path>`
3. Contract or schema: `<path>`
4. Tests: `<path>`

## Gotchas

## History
<!-- Newest first; one line per finished change. -->
- <YYYY-MM-DD> [<title>](../changes/<date>-<slug>/report.md)
