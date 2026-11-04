# Current state
<!-- agent-kit 1.7: template CURRENT_STATE -->
Updated: 2026-11-04

- Running: nothing. No service code exists yet.
- Last verified: 2026-11-04. `check-docs` was clean; `kit.mjs status .` showed agent-kit 1.7, set all, tools claude and codex, with 22 skills in `.claude/skills/` and in `.agents/skills/`, installed from agent-kit `marco/main` at 0e27ae5.
- In flight: none being built. Ready specs: E0.1, E0.2, E0.3, E0.5, E0.7, E6.3 and E7.1. Draft until their inputs merge: E0.4, E0.6 and E0.8 (all in `docs/wp/`). The setup review is done: ECC's loop, build modes ([ADR-009](decisions/ADR-009-build-modes.md)), continuous-learning-v2, ponytail (optional, off), kit copies for Codex, and the contract gaps found by the review (in the contracts and ledger `AGENTS.md`).
- Half-done / uncommitted: none.
- Blocked / needs owner: toolchains to install (.NET 10, Go, GNU make; Node v26 LTS is installed); the requirements document; teammates' names and OSes; a GitHub remote. Untried: whether Codex and Cursor really load the skill copies (check once in each tool).
- Next step: install the toolchains in [the user guide](../USER-GUIDE.md) (make, .NET 10, Go, and Codex CLI if wanted). Then run E0.1 (the first baseline run; tag `wp/E0.1-base`). In parallel: install .NET 10, prepare E6.3's 3 hidden checks outside the repo, tag `wp/E6.3-base`, and run [E6.3](../wp/E6.3.md) with the baseline agent (Claude Code). Do the same for E7.1 once Go is installed (2 hidden checks). The next spec is E3.1 or E0.4, which needs E0.1 to E0.3 first, so Layer 0 specs come next.
