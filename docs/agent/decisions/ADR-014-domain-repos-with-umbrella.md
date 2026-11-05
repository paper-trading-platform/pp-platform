# ADR-014: Four domain repos under one umbrella repo, joined by a manifest and a lock file
<!-- agent-kit 1.7: template adr -->

Status: Proposed · Date: 2026-11-05 · Supersedes the repository part of [ADR-001](ADR-001-monorepo-and-docs-layout.md). ADR-001's docs layout (agent-kit living docs, plus WP specs in `docs/wp/`) still holds.

## Context
ADR-001 put everything in one monorepo. The owner wants three things one big repo doesn't give:
- versioning and releases per area;
- agents that see only the code they work on;
- repos that stand on their own for grading and a portfolio.

One repo per service (about 14) is too much administration for a small team with under two months. Coding agents also work best when the whole system is reachable from one folder.

## Options considered
| Option | Pros | Cons |
|---|---|---|
| One monorepo (ADR-001) | consistency for free; simplest for agents | no versions per area; agents see everything; not separable for grading |
| One repo per service (about 14) | maximum independence | heavy administration; cross-repo friction |
| By stack (about 6) | one toolchain per repo | features cut across repos; doesn't match how the system is explained |
| **By domain (4) + umbrella** | matches the system's areas (market data, trading, identity and edge, UI); a feature usually stays in one repo; separable for grading | mixed languages inside a repo |
| Joined by git submodules | native pinning | agents and people trip on pointer bumps and detached HEADs |
| **Joined by a manifest + lock file** | plain git in every repo; easy for agents; pinned by `repos.lock` | needs small `make` targets |

## Decision
Five repos on the owner's personal GitHub:

| Repo | Folder in the umbrella | Contains |
|---|---|---|
| **pp-platform** (umbrella; this repo) | the root | `AGENTS.md`, the constitution, `docs/` (ADRs, WP specs, guide), the kit copies and project skills, `.githooks/`, `contracts/` (versioned with git tags named contracts/vX.Y.Z), `deploy/`, `tools/e2e-smoke/`, `repos.yaml`, `repos.lock` |
| **pp-market-data** | `market-data/` | `dataset-prep/` (Python), `ingestion/` (Go), `tick-writer/` (Go), `market-data-api/` (.NET), `ml/` (Python, Extended) |
| **pp-trading** | `trading/` | `ledger/` (.NET), `order-engine/` (Go), `leaderboard/` (.NET, Extended) |
| **pp-identity-edge** | `identity-edge/` | `auth/` (.NET), `gateway/` (.NET), `stream-gateway/` (Go) |
| **pp-web** | `web/` | `dashboard/` (Angular) |

So `services/ledger/` becomes `trading/ledger/`, and `web/dashboard/` keeps its path.

**Joining.**
- `repos.yaml` lists each repo (name, URL, folder, default branch).
- `make clone` clones the missing repos into their folders. Those folders are gitignored in the umbrella.
- `make pull`, `make status` and `make hooks` run across all of them.
- `make lock` writes `repos.lock` (folder → commit) and `make checkout-lock` restores it.
- `make test` and `make lint` fan out over every component folder in every repo.

**Rules that change:**
- **Open the umbrella folder** in every tool (Claude Code, Codex, Cursor). That way the root `AGENTS.md`, the constitution and the skills always apply. Codex is started at the umbrella root.
- **A WP still edits one component folder.** Its branch, commits, base tag and squash merge are in **that folder's repo**. For contract, deploy and e2e WPs, that repo is the umbrella.
- **Base tags and layer tags** are also set in the umbrella, on a commit that updates `repos.lock`, so a comparison or an end-to-end run can restore every repo exactly.
- **Each domain repo has:**
  - a short `AGENTS.md` that points to the umbrella's rules, for when it is opened or graded on its own;
  - its components' own `AGENTS.md` files (moved, not rewritten);
  - a README;
  - its own CI (E0.6);
  - the pre-commit hook (no component code on `main`);
  - a `contracts.version` file naming the contracts tag it builds against. Locally, components read `../../contracts/` from the umbrella.
- Unchanged: one folder per WP, no shared code between components ([ADR-003](ADR-003-no-shared-code.md)), the read models ([ADR-008](ADR-008-published-read-models.md)), merging and pushing ([ADR-013](ADR-013-agents-commit-merge-push.md); "main" means each repo's `main`), and the WP flow.

## Consequences
- Migration (small today, since only E0.1 and E0.2 hold real work and both stay in the umbrella):
  1. create the four domain repos locally;
  2. move the stub component folders into them;
  3. add `repos.yaml`, the `make` targets and per-repo hooks;
  4. update every doc that names a `services/...` path;
  5. make `/wp` multi-repo;
  6. update the roadmap's domain table in a note, and E0.6 (CI per repo).
- The owner creates the four GitHub repos and adds the remotes. Until then, `repos.yaml` uses local paths.
- Agents must run git in the right repo. `/wp` resolves the repo from the WP's domain folder.
- Unverified: Codex started inside a domain repo stops at that repo's git root and doesn't see the umbrella's `AGENTS.md`. Hence the rule to start at the umbrella root, and the pointer in each domain `AGENTS.md`.

## Revisit if
Cross-repo WPs become common (then merge repos), or one domain grows a second team (then split it).
