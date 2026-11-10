# Current state
<!-- agent-kit 1.7: template CURRENT_STATE -->
Updated: 2026-11-10 (end of day)

- Running: the E0.4 compose stack, all 6 services healthy (checked via `docker compose ps` on 2026-11-10); `make -C deploy down` stops it.
- Last verified: 2026-11-10: E0.10 acceptance 5 of 5 (`make -C contracts test` with 23 new tests, `check-pins` OK for four repos); CI on PR #3 (`docs`, `secrets`) green and merged as `2c534b6`; E0.8 acceptance 5/5 (`make test` under `-race`, `make lint`, the two `make e2e` failure paths, empty diff outside the folder) and a fresh-context review with no findings. Same day: E0.4 acceptance 1 to 6 and `make test` 15 of 15 OK, with break-it cases for the `verify` modes. Earlier, 2026-11-06:
  - E0.5: `make test` in `contracts/` passed (tick, event and OpenAPI checks, about 45 seconds), and all 5 acceptance checks passed.
  - Toolchain: Node 26.13 is now the nvm default (it was 18), plus .NET 10.0.403, Go 1.27.3, make 4.4.1, Python 3.13 and uv 0.9.
  - `make status` showed all five repos clean and in sync with the organization paper-trading-platform.
- In flight: E0.6-md (pilot CI for pp-market-data), built and pushed on `wp/E0.6-md-ci` (PR #1 in pp-market-data), NOT merged: the pin job gets `403 Write access to repository not granted` when it fetches pp-platform, so the `CONTRACTS_READ_TOKEN` token cannot read pp-platform (see Blocked). Format checks and the secret scan work (PRs #3, #4, #5). E0.6-tr, E0.6-ie and E0.6-web wait for the pilot. A README fix is on the umbrella branch `wp/E0.6-md-contracts-readme`, unmerged.
  - Done: E0.1, E0.2, E0.3, E0.4, E0.5, E0.6 (umbrella CI; hidden check pending, actionlint not run), E0.7 (open questions), E0.8, E0.9, E0.10 (contract pins; bundles and E0.11 deferred), E0.12 (permissions, ADR-016; hidden check pending). E0.2, E0.3 and E0.5 have hidden checks pending the owner; E0.8's hidden check is pending; E0.9 has an owner review pending.
  - **Ready:** E6.3 (critical area: money), E7.1.
- Repos ([ADR-015](decisions/ADR-015-domain-repos-with-umbrella.md)): the umbrella plus four domain repos, all private in the GitHub organization paper-trading-platform, with team core (write access).
  - Contract releases: contracts/v0.1.0 (ticks and events) and contracts/v0.2.0 (plus OpenAPI) and contracts/v0.3.0 (plus permissions, E0.12), all pushed to origin on 2026-11-10. The domain repos still pin v0.1.0.
  - Release bundles are deferred (E0.10 decision, 2026-11-10); the per-repo CI WPs (E0.6-md, E0.6-tr, E0.6-ie, E0.6-web) are not built yet.
- Half-done / uncommitted: none; local `main` = `origin/main` at the commit that contains this note. Local WP branches (`wp/E0.4-compose`, `wp/E0.8-smoke`, `wp/E0.12-permissions` and older) and the `wp/*-base` tags are kept, not pushed, until the owner says to delete them.
- Blocked / needs owner:
  - fix the `CONTRACTS_READ_TOKEN` token so it can read pp-platform: it needs the organization `paper-trading-platform` as resource owner, repository access that includes `pp-platform`, Contents: Read-only, and organization approval if the org requires it; then update the secret in the four repos and tell me. Also renew it (set in the four domain repos on 2026-11-10) before it expires on 2027-02-08; CI pin jobs fail after that;
  - add OleksiiIzv to team core once they accept the invitation (still pending on 2026-11-06);
  - run E0.5's two hidden checks;
  - triage the friction log at the end of layer 0 (E0.4 added two open entries: readable check scripts, and the untested persistence promise);
  - write E6.3's three and E7.1's two hidden checks outside the repo;
  - add the requirements document; every other undecided topic (teammates, data, deployment, deliverable) is in [open-questions.md](open-questions.md).
  - Later, not needed in layer 0 (owner decision 2026-11-10): a project-scoped fine-grained `GH_TOKEN` for agent sessions (how: [context.md](context.md), "Project-scoped token"). Agents use the owner's `gh` login until then.
  - Untried: whether Codex and Cursor load the skill copies.
- Next step: after the token is fixed, re-run the failed pin jobs on pp-market-data PR #1 and #2 and finish `/wp E0.6-md`; E0.6-tr, E0.6-ie and E0.6-web follow. They are the last Layer 0 WPs (E0.11 is deferred). Hidden checks and `GH_TOKEN` for agents are optional and deferred. E6.3 (critical, money) and E7.1 are Ready and independent. Unverified: E0.4 on a machine other than the owner's Windows 11. Rule from E0.6: docs links into the private domain repos must be written `repo-name:path`.
