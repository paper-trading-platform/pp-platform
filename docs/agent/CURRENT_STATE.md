# Current state
<!-- agent-kit 1.7: template CURRENT_STATE -->
Updated: 2026-11-04

- Running: nothing. No service code exists yet.
- Last verified: 2026-11-04. E0.1 acceptance checks 1–7 passed in Git Bash on the owner's Windows machine; the owner also confirmed the teammate-machine and hidden path-with-spaces checks. `check-docs` was clean.
- In flight: none being built. E0.1 is merged. Ready specs: E0.2, E0.3, E0.5, E0.7 and E6.3. E7.1 is ready once Go is installed. Draft until their inputs merge: E0.4, E0.6 and E0.8 (all in `docs/wp/`). The setup review is done: ECC's loop, build modes ([ADR-009](decisions/ADR-009-build-modes.md)), continuous-learning-v2, ponytail (optional, off), kit copies for Codex, and the contract gaps found by the review (in the contracts and ledger `AGENTS.md`).
- Half-done / uncommitted: none.
- Blocked / needs owner: install Go for E7.1; add the requirements document, teammates' names and OSes, and a GitHub remote. Untried: whether Codex and Cursor really load the skill copies (check once in each tool).
- Next step: tag and run [E0.2](../wp/E0.2.md) in `contracts/`; in parallel, tag and run E0.7 and [E6.3](../wp/E6.3.md). Prepare E6.3's three hidden checks outside the repo. After E0.2 merges, run E0.3 and E0.5 in the same folder; run E7.1 after Go is installed.
