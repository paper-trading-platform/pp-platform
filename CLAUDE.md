@AGENTS.md

## Claude Code
- Kit skills are copied into `.claude/skills/` (and `.agents/skills/` for Codex) from the owner's agent-kit branch `marco/main`; refresh with the command in `docs/agent/context.md` "Agent tooling". Main entry: **/wp** (a project skill, not from the kit) runs a whole work package. Also useful: /resume and /handoff (session start and end), /feature-spec (to turn a roadmap WP into `docs/wp/<ID>.md`), /bugfix, /docs-check, /explain, /next, /plan and /autopilot (only for a whole layer, with the owner's go).
- For critical-area WPs, run the review from a fresh context (a subagent that sees only the diff, the WP spec and the folder's AGENTS.md), and record its findings in the WP's Result section.
- Each folder's `CLAUDE.md` imports that folder's `AGENTS.md`.
