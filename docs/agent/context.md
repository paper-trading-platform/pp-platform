# Context
<!-- agent-kit 1.7: template context -->

## Environment
- Develop: each team member on their own machine. The owner uses Windows 11 with Git Bash and PowerShell. Teammates' OSes are not recorded yet.
- Runs on: the developer's machine, with the docker-compose stack (Layers 0 to 4), then a local kind cluster (Layer 5).
- Reached at: localhost ports, defined in E0.4. No shared or public environment.
- Repo: a monorepo at the root of this checkout. `agent-kit/` and `ECC/` may sit beside the project files as separate local checkouts. They are gitignored and never edited from a project session.

## Run it locally
```bash
make up      # planned in E0.4; today it only prints what will start
make test    # runs `make test` in every folder; today each prints "no tests yet"
```
Required tools ([ADR-004](decisions/ADR-004-toolchain-versions.md); each folder pins its exact version in its first WP):

| Tool | Needed for | Owner's machine, checked 2026-11-03 |
|---|---|---|
| Docker Desktop | compose stack, Testcontainers | installed |
| GNU make | root and per-folder targets | **missing** on Windows: install it (for example `scoop install make` or `choco install make`), or run targets from WSL |
| .NET SDK 10 (LTS) | auth, gateway, market-data-api, ledger, leaderboard | **8.0.411 only**: install .NET 10 |
| Go (current stable) | ingestion, tick-writer, order-engine, stream-gateway | **missing** |
| Node.js (current LTS) and npm | Angular dashboard, kit scripts | was 18.20.4 at the start of the session (end of life), then disappeared from PATH mid-session: install the current LTS |
| Python 3.13 and uv | dataset-prep, ml | Python 3.13 present; uv not checked |
| kind and kubectl | Layer 5 | not checked |

## Configuration
Each service will document its variables in its own `.env.example` (created by its first WP). Real values live in untracked `.env` files on each machine. Never write values here.

## House rules
- Ask before starting long-running services (the compose stack, kind) or anything that downloads large data (E2a.3 is run by a person, not an agent).
- Never push, merge or tag on the remote. Local base tags for comparisons are fine.
- Never read or print `.env` files or credentials.
- Never edit `agent-kit/` or `ECC/` from this project. Kit changes go through the friction log, and then the owner's kit branch.

## Gotchas
- On Windows, the agent's Git Bash may not see tools that PowerShell sees, and the reverse. If a command is "not found", check the other shell and the full path before concluding that it is missing.
