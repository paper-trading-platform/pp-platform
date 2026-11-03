# Plan: <milestone>
<!-- agent-kit 1.7: template plan -->

Status: Draft | Approved | In progress | Done · Date: <YYYY-MM-DD> · Goal: <one sentence> · Report: ./report.md <!-- the milestone report, written by /autopilot once the first change is built -->
<!-- Written by /plan, executed by /autopilot or by hand. The plan is an index: each change has its own folder with brief/spec/report; details live there, not here. -->

## How it will fit together
<!-- For the owner: the architecture after the milestone in one diagram and a few sentences: new modules, data, flows. Each change's spec has the detail. -->

## Decisions needed first
<!-- Proposed ADRs, product decisions and technical decisions that block changes below, with the recommended option. Or "None". -->

## Changes
| # | Change | Lane | Depends on | Critical areas / integrations | Spec status | Approved | Result |
|---|---|---|---|---|---|---|---|
| 1 | [<title>](../<date>-<slug>/spec.md) | normal | — | — | Draft | | |

## Assumptions
<!-- Defaults taken where the owner didn't answer. Each one can be overruled before approval. -->

## Owner preferences
- Explanation level: brief | detailed <!-- how much "In short", walkthrough and diagram detail specs and reports carry -->
- Technical decisions: ask me | decide and record <!-- default: ask for decisions in the spec's table; "decide and record" lets the builder choose the recommended option -->
- Review checkpoints: after each change | at the end <!-- autopilot pauses for questions after each change, or only gives the milestone tour at the end -->
- Mockups: always for UI changes | ask per change | never <!-- only when the milestone has UI changes; specs record each answer in a Mockups line -->

## Autopilot permissions
<!-- What the builder may do without asking. Anything not listed is not allowed. Conservative by default. -->
- Allowed: create branches, commit to them, run tests and the gate, write reports and update docs.
- Not allowed without asking: push, open PRs, merge, deploy, run migrations or change data on a real environment, post anywhere, change the board.

## Log
<!-- One line per autopilot run: date, what was done, where it stopped and why. -->
