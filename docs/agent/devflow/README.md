# Dev flow

How we improve the way we build with agents ([constitution §7](../../CONSTITUTION.md#7-improving-the-dev-flow), [ADR-007](../decisions/ADR-007-devflow-improvement-loop.md)).

| File | What it is | Who writes |
|---|---|---|
| [friction-log.md](friction-log.md) | What slowed us or hurt quality, with evidence and a proposed fix | any agent or person, at handoff |
| [ecc-backlog.md](ecc-backlog.md) | ECC ideas worth trying, mapped against what agent-kit already does | the owner, or an agent when asked |
| [working-modes.md](working-modes.md) | ECC's loop mapped onto a WP, the two build modes, and when to use ponytail | the owner |
| [agent-comparison.md](agent-comparison.md) | The protocol and the run-record format for comparing agents on WPs | the owner |

Run records go in `runs/<WP-ID>/<run-id>.md` (a folder created by the first comparison).

**The loop:** friction entry → triage (end of each layer, or at 5 open entries) → experiment in this project (measured with the comparison protocol when possible) → promote into agent-kit on `marco/main` → reinstall the kit here → upstream by PR when the owner decides.
