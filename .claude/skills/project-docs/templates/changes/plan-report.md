# Milestone report: <milestone>
<!-- agent-kit 1.7: template plan-report -->

Date: <YYYY-MM-DD> · Plan: ./plan.md · State: finished | stopped at <change> (<why>)
<!-- Written by /autopilot at the end of a run, and updated at every checkpoint or stop, so a stopped run has one too. It is the milestone tour, kept: someone who didn't watch the run reads this first, then the change reports it links. Facts only from the change reports, the plan and the diff; nothing here is new evidence. -->

## Summary
<!-- 3–6 bullets: what the milestone added, in plain words, for the owner. -->

## How it fits together now
<!-- The architecture after the milestone: the diagram from architecture.md (updated by the changes), then a few sentences on how the new pieces work together, the main flow from trigger to result. Point to each feature doc for detail. -->
```mermaid
flowchart LR
  a[<trigger>] --> b[<new component>] --> c[(<data>)]
```

## Data that now exists
<!-- New or changed tables, collections, files, stores; one line each with what one item means. "None" is valid. -->

## Decisions worth knowing
<!-- Across all changes: the plan's decisions and the implementation decisions from the reports that matter beyond one change. Link the report each came from. -->

## New terms
<!-- Every term the milestone added to glossary.md, one line each. -->

## Status
<!-- One row per change in the plan, in plan order. -->
| # | Change | Status | Branch | Tests | Report | Needs the owner |
|---|---|---|---|---|---|---|
| 1 | <title> | done / blocked / skipped | `<branch>` | <gate result, key checks> | [report](../<date>-<slug>/report.md) | <none / what> |

## Not verified and follow-ups
<!-- Collected from the change reports: what wasn't verified, open follow-ups, findings in other projects. Each with the report it came from. -->
