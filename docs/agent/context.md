# Context
<!-- agent-kit 1.7: template context -->

## Environment
- Develop: each team member on their own machine. The owner uses Windows 11 with Git Bash and PowerShell. Teammates' OSes are not recorded yet.
- Runs on: the developer's machine, with the docker-compose stack (Layers 0 to 4), then a local kind cluster (Layer 5).
- Reached at: localhost ports, defined in E0.4. No shared or public environment.
- Repos: this checkout is the umbrella **pp-platform**. The four domain repos live inside it as `market-data/`, `trading/`, `identity-edge/` and `web/`: separate git repos, gitignored here, cloned with `make clone` ([ADR-015](decisions/ADR-015-domain-repos-with-umbrella.md)). Until the GitHub repos exist, they are local repos with no remote. `agent-kit/` and `ECC/` may also sit here as separate local checkouts; they are gitignored and never edited from a project session.
- Open the **umbrella folder** in every tool, and start Codex at the umbrella root. Inside a domain repo, Codex stops at that repo's git root and would miss the root `AGENTS.md` (unverified, but assumed).

## Run it locally
```bash
make clone   # first time: the four domain repos (needs their URLs in repos.json)
make hooks   # once per clone: git hooks in every repo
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

## Agent tooling
**agent-kit is already installed in this repo.** Its skills are copied in and committed, so a fresh clone works in every tool with no setup:

| Tool | Reads the rules from | Reads kit skills from |
|---|---|---|
| Claude Code | `CLAUDE.md` (imports `AGENTS.md`), plus each folder's `CLAUDE.md` when it works there | `.claude/skills/` |
| Codex CLI | `AGENTS.md`, from the repo root down to the folder it starts in (start Codex in a service folder to get that folder's rules too) | `.agents/skills/` |
| Cursor | `AGENTS.md`, root and nested | `.agents/skills/` and `.claude/skills/` (both folders, so each skill appears twice in Cursor; harmless, and logged in the friction log) |

`.agent-kit.json` records the kit version, the skill set, the tools and a hash of every copied file.

**Project skills** (ours, not the kit's): `wp` lives in `.claude/skills/wp/`, which is the source. After editing it, run `make sync-skills` to copy it to `.agents/skills/wp/` for Codex. A kit refresh leaves it alone, because it isn't in `.agent-kit.json`.

**Git hook:** run `make hooks` once per clone. It sets `core.hooksPath=.githooks`, whose pre-commit hook refuses WP code (contracts, deploy, services, tools, web, root Makefile) committed directly on `main`. Squash merges and docs commits are allowed. The same hook first runs the **secret scan** (E0.13, every branch, all five repos): it refuses a commit that adds a private key, a well-known token or a key-named file, never prints the secret, and fails closed if Node is missing. A known-fake fixture line can carry `secret-scan: allow`; there is no override variable. Details: `.githooks/README.md`.

**When to refresh the copies:** whenever the kit changes on `marco/main` (for example a ported ECC piece, or a fix from the friction log). Nothing updates automatically. Run this from the repo root, with the kit checkout beside the project files:
```bash
git -C agent-kit switch marco/main
node agent-kit/project-docs/scripts/kit.mjs install . --set all --tools claude,codex
node agent-kit/project-docs/scripts/kit.mjs status .
```
Then commit `.claude/skills/`, `.agents/skills/` and `.agent-kit.json` together (`chore(kit): refresh agent-kit to <commit>`). Never edit the copies in this repo: change the kit, then reinstall. A copy edited by hand is listed and left alone by `install`.

Teammates don't need the kit checkout unless they refresh the copies. The kit's per-person installer (`install.ps1` / `install.sh`) is **not** needed for this project.

**Optional per-person tools** (not committed, off by default): ponytail ([working-modes.md](devflow/working-modes.md#ponytail-optional-per-person)).

## GitHub
- The five repos live in the organization **paper-trading-platform** (Free plan), all private: pp-platform, pp-market-data, pp-trading, pp-identity-edge, pp-web. They moved there from the owner's account on 2026-11-05; the old URLs redirect. Checked with `gh repo list paper-trading-platform`.
- Team **core** has write access to all five. The owner is an organization admin. Invite teammates in the organization settings, then add them to core: `gh api -X PUT orgs/paper-trading-platform/teams/core/memberships/<user> -f role=member`.
- Free plan limit: branch protection and rulesets don't apply to private repos. The local pre-commit hook (`make hooks`) is the guard.

**Project-scoped token for agents (recommended).** Don't let agents use your account-wide `gh auth login` token or SSH key: they reach every repo you can. Instead, each person creates a **fine-grained personal access token** in the browser (Settings → Developer settings → Fine-grained tokens) with:
- resource owner: paper-trading-platform;
- repositories: only the five pp-* repos;
- permissions: Contents read and write, Pull requests read and write, Workflows read and write (needed for CI files in E0.6), Metadata read;
- an expiry, for example 90 days.

Give it to tools for this project only, never in a committed file. `gh`, and git over HTTPS through gh's credential helper, read `GH_TOKEN` from the environment:
- Claude Code: in your own gitignored .claude/settings.local.json (create it if missing), add `"env": { "GH_TOKEN": "<token>" }`.
- Codex and Cursor: export `GH_TOKEN` in the terminal session (or with a gitignored, per-folder env tool) before starting the agent.

## Configuration
Each service will document its variables in its own `.env.example` (created by its first WP). Real values live in untracked `.env` files on each machine. Never write values here.

## House rules
- Ask before starting long-running services (the compose stack, kind) or anything that downloads large data (E2a.3 is run by a person, not an agent).
- Agents may commit, merge into `main` and push branches and `main` ([ADR-013](decisions/ADR-013-agents-commit-merge-push.md)); critical-area merges wait for the owner's OK. Local tags (base tags) are fine. Never force-push or rewrite `main`, push tags, or delete remote branches or tags without the owner's word.
- Never read or print `.env` files or credentials.
- Never edit `agent-kit/` or `ECC/` from this project. Kit changes go through the friction log, and then the owner's kit branch.

## Gotchas
- On Windows, the agent's Git Bash may not see tools that PowerShell sees, and the reverse. If a command is "not found", check the other shell and the full path before concluding that it is missing.
- A `make.exe` installed through WinGet's Links directory may be available in PowerShell but absent from an already-open Git Bash session. Restart Git Bash after installation, or add the installation directory to its `PATH` for that session before running root targets.
- Checking out an umbrella commit from before the repo split (ADR-015, 2026-11-05) restores the old `web/dashboard/` files on top of the pp-web repo, and switching back deletes them from its working tree. Fix: `git -C web checkout -- .`. The same applies to any path the two repos share.
- In Git Bash, `docker exec`-style commands that pass a container path (`/opt/kafka/bin/...`) get the path rewritten to a Windows one. Prefix such an ad-hoc command with `MSYS_NO_PATHCONV=1`. But do not export it (or `MSYS2_ARG_CONV_EXCL`) for the whole shell: `make test` hands host paths to docker.exe and then fails with `Couldn't find env file: C:\c\Users\...`.
- Compose volumes must be mounted where the service really writes. A mount at a wrong path stays silently empty and `make test` stays green; only a write-a-marker, `make down && make up`, read-it-back check (E0.4 acceptance 4) shows it. Kafka's data dir is set by `KAFKA_LOG_DIRS=/var/lib/kafka/data` in `deploy/compose/docker-compose.local.yml`.
- Kafka topics are created with `--if-not-exists`; only `cleanup.policy` is set again on every `up` (E17.1a), so a topic's compaction is fixed in place. Changing partitions or retention in `topics.yaml` or `.env` on an existing volume makes `make test` fail until `make nuke` (or a manual alter).
