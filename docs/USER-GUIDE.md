# User guide

How to set up your machine, open the project in Claude Code, Codex or Cursor, and work through a work package (WP). This is for people on the team; agents read [AGENTS.md](../AGENTS.md) and the [constitution](CONSTITUTION.md) instead.

## 1. One-time setup

### Toolchains
Install these once. The Windows commands use winget; macOS and Linux users use their package manager. Check the result with `make check-tools` (added by E0.1) or with each tool's `--version`.

| Tool | Needed for | Windows |
|---|---|---|
| Git and Git Bash | everything; run every `make` target from **Git Bash** | `winget install Git.Git` |
| Docker Desktop | the dev stack (E0.4), Testcontainers | `winget install Docker.DockerDesktop` |
| GNU make | `make up`, `make test` | `winget install ezwinports.make` (or `scoop install make`) |
| Node.js LTS | contracts tooling, kit scripts, Angular | `winget install OpenJS.NodeJS.LTS` |
| .NET 10 SDK | auth, gateway, market-data-api, ledger | `winget install Microsoft.DotNet.SDK.10` |
| Go (stable) | ingestion, tick-writer, stream-gateway, order-engine, e2e-smoke | `winget install GoLang.Go` |
| Python 3.13 and uv | dataset-prep, ml | `winget install Python.Python.3.13 astral-sh.uv` |
| kind and kubectl | Layer 5 only | `winget install Kubernetes.kind Kubernetes.kubectl` |

Open a new terminal after installing, so PATH is refreshed.

### Agents
**You do not install agent-kit or ECC.** The kit's skills are already copied into this repo, so cloning it is enough:

| Tool | Install | What it reads here | Check that it works |
|---|---|---|---|
| **Claude Code** | the desktop app, or the CLI (`claude`) | `CLAUDE.md` → `AGENTS.md`; each folder's `CLAUDE.md`; skills in `.claude/skills/` | open the repo folder and type `/next`: it should answer from `docs/agent/` |
| **Codex CLI** | `npm install -g @openai/codex`, then run `codex` and sign in | `AGENTS.md` from the repo root down to the folder you start in; skills in `.agents/skills/` | run `codex` in the repo root, type `/skills`, and look for `next` and `resume` |
| **Cursor** | already installed | `AGENTS.md` (root and nested); skills in `.agents/skills/` and `.claude/skills/` | open the folder, type `/` in the Agent chat, and look for the kit skills. Each may be listed twice; that's expected |

Nothing else is needed. Don't run agent-kit's `install.ps1`, and don't install the ECC plugin. Both would change what agents see, and comparisons would no longer be fair.

### The repos, and getting them
The project is five git repos ([ADR-015](agent/decisions/ADR-015-domain-repos-with-umbrella.md)). **pp-platform** is the umbrella: rules, docs, contracts, deploy, e2e. It holds four domain repos inside it, each cloned into its own folder: **pp-market-data** in `market-data/`, **pp-trading** in `trading/`, **pp-identity-edge** in `identity-edge/` and **pp-web** in `web/`. You always open the umbrella folder, so it feels like one repo.

```bash
git clone <pp-platform url> pp-trade && cd pp-trade
make clone    # clones the four domain repos listed in repos.json
make hooks    # once per clone: the git hook in every repo (no WP code committed on main)
make status   # branch and clean/dirty state of all five
```
**First time only (the owner):** after `gh auth login`, run `sh scripts/github-setup.sh` to see what it would do, then `sh scripts/github-setup.sh --apply`. It creates the five repos on GitHub (private by default; `--public` to change), adds the remotes, pushes and records the URLs in `repos.json`.

`make pull` updates all five. A WP's commits go to the repo that owns its folder, and `/wp` handles that. Its spec and Result stay in the umbrella.

### Optional: ponytail
Installed per person, **off by default**. Details: [working modes](agent/devflow/working-modes.md#ponytail-optional-per-person).

| Tool | Install |
|---|---|
| Claude Code | `/plugin marketplace add DietrichGebert/ponytail`, then `/plugin install ponytail@ponytail` |
| Codex | `codex plugin marketplace add DietrichGebert/ponytail`, then `codex plugin add ponytail@ponytail`, then trust its hooks in `/hooks` |

Set `PONYTAIL_DEFAULT_MODE=off`. Then switch it with `/ponytail full`, `/ponytail lite` or `/ponytail off`.

## 2. The daily loop

Every WP follows **Plan → Test → Implement → Review → Verify → Remember → Improve** ([constitution §4](CONSTITUTION.md#4-how-work-flows)). You don't type that workflow: the project's **`wp` skill** runs it.

| You type (Claude Code, Cursor) | In Codex | What happens |
|---|---|---|
| `/wp` | `$wp` | proposes the next Ready WP whose inputs are merged; you say yes |
| `/wp E0.3` | `$wp E0.3` | the whole WP: preflight, then branch from `wp/E0.3-base`, build in the spec's build mode, run the checks (shown to you), fill in the Result, squash-merge, update the state |
| `/wp E0.2 closeout` | `$wp E0.2 closeout` | the work landed without the flow: it runs the checks, fills in the Result and updates the state, without rewriting `main` |
| `/wp E6.3 run codex` | `$wp E6.3 run codex` | a comparison run: its own run branch, a run record, no merge (you pick the winner) |

Where you still come in:
- **clarify-first WPs:** the agent lists its questions before coding; you answer.
- **critical-area WPs** (ledger, auth, order-engine fills): it stops before merging and asks for your OK.
- **hidden checks:** copy them in from `../pp-trade-hidden/<ID>/` and run them, then replace "pending" in the Result with the real result.
- **no spec yet:** `/wp` offers to write it from the template, and you answer its questions.

Around it: start a session with `/resume` and end it with `/handoff`. If something slowed you down, the agent adds a [friction log](agent/devflow/friction-log.md) entry.

## 3. Comparing agents on a WP
Full protocol: [agent-comparison.md](agent/devflow/agent-comparison.md). The short version:
```bash
git -C trading worktree add ../wt-E6.3-claude-1 -b wp/E6.3-run-claude-1 wp/E6.3-base
git -C trading worktree add ../wt-E6.3-codex-1  -b wp/E6.3-run-codex-1  wp/E6.3-base
```
- Open each worktree in its own tool, and give each the same command: `/wp E6.3 run claude` or `$wp E6.3 run codex`.
- Change **one** variable per experiment: the agent, the build mode, the ponytail level, the model, or the effort.
- Count every message you send after the first prompt.
- Record one run file per run in `docs/agent/devflow/runs/E6.3/`.
- Merge only the run you picked, then remove the worktrees with `git -C trading worktree remove ../wt-E6.3-claude-1`. (`/wp E6.3 run claude` creates the worktree for you.)

## 4. Command cheat sheet

**make**, run from the repo root in Git Bash:

| Command | Does |
|---|---|
| `make` / `make help` | lists the targets (E0.1) |
| `make check-tools` | shows which toolchains are installed (E0.1) |
| `make up` / `make down` | starts or stops the dev stack (real from E0.4) |
| `make test` / `make lint` | every folder's tests or linters |
| `make -C trading/ledger test` | one folder only |
| `make docs` | checks the docs |
| `make hooks` | turns on the git hook (once per clone) |
| `make sync-skills` | after editing a project skill in `.claude/skills/`, copies it to `.agents/skills/` for Codex |

**Kit skills.** Type `/name` in Claude Code and Cursor, or `$name` in Codex:

| Skill | Use it when |
|---|---|
| `wp` | **the main one:** runs a work package end to end (`/wp`, `/wp <ID>`, `/wp <ID> closeout`, `/wp <ID> run <agent>`) |
| `resume` / `handoff` | starting / ending a session |
| `next` | you're unsure what to do next |
| `feature-spec` | turning a roadmap row into `docs/wp/<ID>.md` |
| `bugfix` | something is broken: reproduce it, write a failing test, then fix |
| `explain` | you want to understand code an agent wrote |
| `docs-check` | you suspect the docs no longer match the code |
| `pr` | a WP is ready and you want the PR text (no staging or prod here) |
| `plan` / `autopilot` | a whole layer planned and built in one go; only with the owner's go |

**Keeping the kit up to date.** Only when agent-kit's `marco/main` branch changed:
```bash
git -C agent-kit switch marco/main && git -C agent-kit pull
node agent-kit/project-docs/scripts/kit.mjs install . --set all --tools claude,codex
git add .claude/skills .agents/skills .agent-kit.json && git commit -m "chore(kit): refresh agent-kit"
```
Teammates don't run this: they get the new copies with `git pull`.

## 5. Rules worth remembering
- Agents may commit, merge and push. Critical-area WPs (ledger, auth, order-engine fills) merge only after you say OK. Deploying, deleting data and force-pushing stay yours.
- One WP, one folder. A change to `contracts/` is its own WP.
- Money is never a float, anywhere.
- Don't edit `.claude/skills/` or `.agents/skills/` by hand: change the kit, then refresh.
- Hidden checks live outside the repo, so agents can't see them.

## 6. If something goes wrong
| Symptom | Fix |
|---|---|
| `make: command not found` | install GNU make and reopen Git Bash; run make from Git Bash, not PowerShell |
| A tool works in PowerShell but not in Git Bash (or the reverse) | open a new terminal after installing; check `where <tool>` |
| Codex doesn't see this folder's rules | start Codex in that folder (it reads `AGENTS.md` from the root down to where it starts) |
| An agent edits files outside the WP folder | stop it, revert those files, and add a friction-log entry; it is a spec or prompt problem worth fixing |
| `check-docs` reports an error | fix it before merging; it means a doc points at something that doesn't exist |

More on where everything lives: [AGENTS.md](../AGENTS.md) → "Where things are".
