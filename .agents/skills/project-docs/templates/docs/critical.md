# Critical areas
<!-- agent-kit 1.7: template critical -->

<!-- The risk map: the parts of this project where a mistake is expensive. Living doc. Every entry is confirmed by the owner; agents propose candidates (see project-docs "Critical areas") but never add an entry on their own. Keep it short: if everything is critical, nothing is. Point at real files; invariants live in features/ and are linked, not copied. -->

Changes that touch an area below follow its extra rules, on top of the normal flow.

## <Area name>
- Where: `<paths or modules>`
- Why it's critical: <money / data loss / security / external writes / legal / availability>, in one sentence
- Blast radius: <who is affected and how badly if it's wrong>
- Invariants: <link to features/<name>.md or integrations/<service>.md sections>
- Extra rules for changes:
  - <e.g. never the tiny lane: always a spec with a threat check>
  - <e.g. break-it check mandatory for its key tests>
  - <e.g. owner reviews the PR; prod spot-check named in the release plan>
- Tests that guard it: `<test files or names>`
- Details: [critical/<area>.md](critical/<area>.md) <!-- only when the area has its own file; otherwise delete this line -->
- Confirmed by the owner: <YYYY-MM-DD>

## Candidates not confirmed
<!-- Areas an agent proposed that the owner hasn't confirmed or rejected yet, each with the signal that triggered it. Until the owner decides, a candidate gets the default extra rules anyway (fail safe): a mistake there is just as expensive before anyone has confirmed it. Rejected ones are removed with a one-line reason in the change report. -->
