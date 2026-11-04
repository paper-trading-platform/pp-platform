# Current state
<!-- agent-kit 1.7: template CURRENT_STATE -->
Updated: 2026-11-04

- Running: nothing. No service code exists yet.
- Last verified: 2026-11-04. `check-docs` was clean; `kit.mjs status .` showed agent-kit 1.7, set all, tools claude and codex, with 22 skills in `.claude/skills/` and in `.agents/skills/`, installed from agent-kit `marco/main` at 0e27ae5.
- In flight: [docs/wp/E6.3.md](../wp/E6.3.md) is Ready (money primitives; scales in [ADR-010](decisions/ADR-010-money-representation.md)). The setup review is done: ECC's loop, build modes ([ADR-009](decisions/ADR-009-build-modes.md)), continuous-learning-v2, ponytail (optional, off), kit copies for Codex, and the contract gaps found by the review (in the contracts and ledger `AGENTS.md`).
- Half-done / uncommitted: none.
- Blocked / needs owner: toolchains to install (.NET 10, Go, GNU make; Node v26 LTS is installed); the requirements document; teammates' names and OSes; a GitHub remote. Untried: whether Codex and Cursor really load the skill copies (check once in each tool).
- Next step: install .NET 10, prepare E6.3's 3 hidden checks outside the repo, tag `wp/E6.3-base`, and run [E6.3](../wp/E6.3.md) with the baseline agent (Claude Code). Meanwhile, spec the next starter WP (E7.1, which also needs nothing).
