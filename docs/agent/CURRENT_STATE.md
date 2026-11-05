# Current state
<!-- agent-kit 1.7: template CURRENT_STATE -->
Updated: 2026-11-05

- Running: no services. Docker Desktop's Linux engine was unavailable when checked with `docker ps` on 2026-11-04.
- Last verified: 2026-11-05. E0.9 acceptance 4/4 passed: `make docs`, ADR-014/ADR-003 review, living-doc review and the outside-`docs/` diff; its owner review remains pending. E0.3 acceptance 4/4 passed on the owner's Windows machine: `npm ci && make test`, the `65432.1` valid-fixture rejection, the `OrderOpened` schema check and the outside-`contracts/` diff; its two hidden checks remain pending the owner. `make -C contracts test lint` and `make docs` passed. E0.2 acceptance 4/4 passed; its two hidden checks remain pending the owner. E0.1 acceptance checks 1–7 passed on 2026-11-04.
- In flight: none. E0.3 is merged on `main` as `583c209`; acceptance 4/4 passed and its two hidden checks are pending the owner. E0.2 is closed out on `main`: implementation commits `bf96a75` and `f3672a9`, then closeout squash commit `c8799fe`; acceptance 4/4 passed and hidden checks are pending the owner. Ready specs: E0.5, E0.7 and E6.3. E7.1 is ready once Go is installed. Draft until their inputs merge: E0.4, E0.6 and E0.8 (all in `docs/wp/`). The setup review is done: ECC's loop, build modes ([ADR-009](decisions/ADR-009-build-modes.md)), continuous-learning-v2, ponytail (optional, off), kit copies for Codex, and the contract gaps found by the review (in the contracts and ledger `AGENTS.md).
- Pending merge: E0.9 is complete on `wp/E0.9-contract-repository-strategy`; it records the target separate-repository topology only. Migration, release bundles and conformance CI remain unbuilt.
- Half-done / uncommitted: none.
- Blocked / needs owner: install Go for E7.1; add the requirements document, teammates' names and OSes, and a GitHub remote. Untried: whether Codex and Cursor really load the skill copies (check once in each tool).
- Next step: tag and run [E0.5](../wp/E0.5.md), E0.7 or [E6.3](../wp/E6.3.md); E0.4's inputs are now merged, but its spec remains Draft. Prepare E6.3's three hidden checks outside the repo. Run E7.1 after Go is installed.
