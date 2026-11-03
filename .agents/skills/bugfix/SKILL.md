---
name: bugfix
description: Fix a bug the disciplined way: reproduce it, write a test that fails because of it, find the root cause (the mechanism, not just where it shows), make the smallest fix in the right place, prove the test goes red→green, look for the same mistake elsewhere, check data impact, and record it all in changes/<date>-<slug>/bug.md. Use whenever the user reports something behaving wrongly ("this is broken", "bug", "doesn't work", "wrong number", "crashes when", "fix issue #N" for a bug, a stack trace or an error message to fix), even if they just paste an error. Not for new features (feature-brief/feature-spec) or production outages in progress (incident first).
---
<!-- agent-kit 1.7: skill bugfix -->

# Bug fix

A fix without a test that failed first is a guess: it may fix a different thing, or nothing, and the bug can come back unnoticed. The order below exists to prevent exactly that.

Read `../project-docs/SKILL.md` (structure, lanes) and the template `templates/changes/bug.md` there. In the project, read `AGENTS.md` (commands, rules), `testing.md`, and the `features/<name>.md` for the area.

If production is broken right now, stop the bleeding first with the `incident` skill (rollback, flag off); come back here for the real fix.

## 1. Pin down the symptom

From the report or issue (`gh issue view <N> --json title,body,comments`) and the conversation: what is observed, what was expected, where, since when, how often. If key facts are missing (which record, which page, which input), ask once, with your best guess as the default.

## 2. Reproduce

Find the shortest reliable way to make it happen, then turn that into an automated test at the lowest level that shows it (unit before integration before end-to-end). Run it and see it fail **for the right reason**: the assertion about the buggy behavior, not a setup error. Keep the failing output; it's evidence.

If you can't reproduce it, don't fix by guessing. Write down what you tried in `bug.md` (status `Investigating`), list what would help (logs, the exact input, the time it happened), and ask.

## 3. Root cause

Explain the mechanism with file references: why the code does the wrong thing, not just which line. Check whether the docs (feature invariants, spec) said the right thing and the code drifted, or whether the docs were wrong too.

## 4. Fix

Make the smallest change that fixes the mechanism, at the place where the mistake is, not where the symptom appears. Don't refactor or add features alongside; note them as follow-ups. If the right fix crosses an architectural rule or a security boundary, stop and raise it (a Proposed ADR via the spec flow) instead of patching around it.

## 5. Prove it

- The new test now passes; the test run before the fix failed. Record both.
- The full gate from `AGENTS.md` passes.
- Search for the same pattern elsewhere (same function misuse, same copy-pasted logic). Fix obvious siblings with their own tests, or list them.

## 6. Data and docs

- Data impact: did the bug write wrong data? Say what the fix corrects going forward and what it doesn't fix retroactively; propose a repair as a separate, explicit step if needed. Never run a data repair against production without the owner's OK.
- Add a Gotcha to the right doc if this was a trap someone else will hit, and clarify the feature's invariant if it was ambiguous.
- `CURRENT_STATE.md`: the fix and its verification.

## 7. Record and hand over

Write `docs/agent/changes/<YYYY-MM-DD>-<issue?>-<slug>/bug.md` from the template: symptom, reproduction, root cause, fix, regression test with red and green evidence, same-pattern search, data impact, docs updated. Status `Fixed` only if the gate passed.

Then report in a few lines (root cause in one sentence, the test, the evidence, anything not fixed) and suggest `/pr`.
