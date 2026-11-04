# Current state
<!-- agent-kit 1.7: template CURRENT_STATE -->
Updated: 2026-11-04

- Running: no services. Docker Desktop's Linux engine was unavailable when checked with `docker ps` on 2026-11-04.
- Last verified: 2026-11-04. E0.1 acceptance checks 1–7 passed in Git Bash on the owner's Windows machine; the owner also confirmed the teammate-machine and hidden path-with-spaces checks. `check-docs` is clean.
- In flight: none being built. E0.1 is merged. Ready specs: E0.2, E0.3, E0.5, E0.7 and E6.3. E7.1 is ready once Go is installed. Draft until their inputs merge: E0.4, E0.6 and E0.8 (all in `docs/wp/`). The setup review is done: ECC's loop, build modes ([ADR-009](decisions/ADR-009-build-modes.md)), continuous-learning-v2, ponytail (optional, off), kit copies for Codex, and the contract gaps found by the review (in the contracts and ledger `AGENTS.md`).
- Half-done / uncommitted: handoff documentation updates in `docs/wp/E0.1.md`, `docs/agent/ROADMAP.md`, `docs/agent/CURRENT_STATE.md`, `docs/agent/context.md` and `docs/agent/devflow/friction-log.md`; ready for owner review and commit.
- Blocked / needs owner: install Go for E7.1; add the requirements document, teammates' names and OSes, and a GitHub remote. Untried: whether Codex and Cursor really load the skill copies (check once in each tool).
- Next step: tag and run [E0.2](../wp/E0.2.md) in `contracts/`; in parallel, tag and run E0.7 and [E6.3](../wp/E6.3.md). Prepare E6.3's three hidden checks outside the repo. After E0.2 merges, run E0.3 and E0.5 in the same folder; run E7.1 after Go is installed.
