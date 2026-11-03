# Bug: <short description of the wrong behavior>
<!-- agent-kit 1.7: template bug -->

Status: Investigating | Fixed | Won't fix · Date: <YYYY-MM-DD> · Issue: <org/repo#N or none> · Severity: S1 users blocked or data wrong | S2 degraded | S3 minor · PR: <link or pending>
<!-- Written by /bugfix. The order matters: reproduce, then a failing test, then the fix. A fix without a test that failed first is a guess. -->

## Symptom
- Observed: <what happens>
- Expected: <what should happen>
- Where and since when: <screen / endpoint / job; first seen; how it was reported>

## Reproduction
<!-- The shortest reliable steps, or the failing test that reproduces it. If it can't be reproduced, say what was tried and stop before "fixing". -->

## Root cause
<!-- The mechanism, with file references. Why it happens, not just where. -->

## Fix
<!-- What changed and why this is the right place to fix it (not just where the symptom showed). -->

## Regression test
- Test: `<name>` in `<file>`
- Before the fix: <red — paste the failing assertion line>
- After the fix: <green>

## Same pattern elsewhere
<!-- Searched for the same mistake in other places? What was found and fixed or filed. -->

## Data impact
<!-- Was wrong data written? What is corrected, what is not fixed retroactively, and how to check. Or "None". -->

## Docs updated
<!-- Gotcha added to the right doc, features/<name>.md if an invariant was clarified. -->
