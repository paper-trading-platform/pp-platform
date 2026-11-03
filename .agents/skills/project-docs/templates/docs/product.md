# <Project name>
<!-- agent-kit 1.7: template product -->

<!-- Written by /new-project or /adopt-project from the owner's answers. This is the "why" every brief refers back to, and the first page a new person reads: keep it about the product, in plain words. -->
<One-sentence pitch.>

## Problem
<!-- The mechanism, not the symptom: what breaks or is missing today, for whom, and why the current way fails. "People can't find X" is a symptom; "X lives in three spreadsheets that nobody owns, so updates get lost" is a mechanism. -->

## What it does
<!-- The capabilities that exist today, in plain words, each linked to its feature doc. Not plans: those are in ROADMAP. -->
- <capability>: [features/<name>.md](features/<name>.md)

## How it fits
<!-- Who and what talks to it, as one diagram: users, other apps, external services, scheduled triggers. Details in architecture.md and integrations/. -->
```mermaid
flowchart LR
  people[<users>] --> app[<this project>]
  app --> svc[<external service>]
```

## Users
<!-- One block per persona. Skip demographic fields unless they actually change design decisions. Briefs reference these by name instead of re-describing users. -->
### <Persona name>
- Goal, in their own words: "<…>"
- Context and mindset: <in a rush on a phone / power user at a desk / anxious about money / …>
- How often, on what device: <…>

## Platforms and access
<!-- Where it runs and who can reach it: public web, private network or VPN only, internal team, app stores. -->

## Success
<!-- How we will know it works. Measurable where possible ("a new order appears in the dashboard within 5 minutes"), honest where not. -->

## Non-goals
<!-- What this project deliberately will not do. This list prevents scope creep and stops agents from "helpfully" building it. -->

## Constraints
<!-- Budget, deadline, data sensitivity (personal data? money?), compliance, required integrations, quotas of external APIs. -->

Words specific to this project: [glossary.md](glossary.md).
