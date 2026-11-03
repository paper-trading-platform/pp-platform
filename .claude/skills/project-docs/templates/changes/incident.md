# Incident: <what broke, in a few words>
<!-- agent-kit 1.7: template incident -->

Status: Open | Mitigated | Resolved | Actions done · Date: <YYYY-MM-DD> · Severity: S1 users blocked or data wrong | S2 degraded | S3 minor · Duration: <detected → resolved>
<!-- Written by /incident after a production problem. Blameless: describe systems and gates, not people. The point is not the story; it is the "What would have caught it" section, which makes the safety net tighter after every incident. -->

## Impact
<!-- Who was affected, what they couldn't do or saw wrong, how many, which data. -->

## Timeline
<!-- Local time with the time zone. Facts only. -->
| Time | Event |
|---|---|
| | Change deployed (<PR link>) |
| | First sign (alert / user report) |
| | Detected by us |
| | Mitigated (how) |
| | Resolved |

## How it was detected
<!-- An alert, a user, by chance? How long between the cause and detection? -->

## Root cause
<!-- The mechanism, with file references. -->

## Why it reached production
<!-- Which gate should have stopped it, and why it didn't: no test for this case, staging differs from prod, check not required, manual step skipped, … -->

## Fix
- Mitigation: <what stopped the bleeding: rollback, flag off, hotfix>
- Permanent fix: <PR link>

## Data repair
<!-- What wrong data was corrected and how; what was not; how to verify. Or "None". -->

## What would have caught it
<!-- The most important section. Each action names the exact doc or check it changes, and is tracked. -->
| Action | Changes | Tracked in |
|---|---|---|
| <e.g. Integration test for cron with an empty sheet> | testing.md row "external service" | <issue> |
| <e.g. Require CI tests on main> | release.md "Checks" + branch protection | <issue> |
| <e.g. Alert on error spike after deploy> | release.md "Watching a release" | <issue> |
