# Open questions
<!-- E0.7. Facts only. Nothing here is a decision unless the Status says `decided`. -->

Everything still undecided about deployment, CI/CD, operations, the team, data, service internals and the graded deliverable. The owner decides each one; some become ADRs. Until then, a row's **Default** is what an agent may assume, never a decision.

- **Default** is either *documented* (a repo doc already says it, linked) or *proposed* (an agent's conservative guess, not a decision). Where nothing is written down, the row says *none yet*.
- **Needed by** is the layer or WP that is blocked without an answer.
- **Status:** `open`, `decided: ADR-NNN` (or the doc that settles it), or `dropped`. When a row is decided, record it in an ADR and shorten the row to a pointer.

## Deployment
| Question | Why it matters | Default | Needed by | Status |
|---|---|---|---|---|
| Is GCP used at all? | cost, time and the cut order | documented: not used; an optional Extended step with a budget alert, and no public URL ([product](product.md)) | E14b, after Layer 5 | decided 2026-12-13 ([ADR-019](decisions/ADR-019-load-test-in-core-extended-on-paper.md)): not used; E14b is design only |
| Which managed services, given TimescaleDB on GCP? | a managed Postgres may not offer the TimescaleDB extension | proposed: run the same containers on GKE, no managed data services | E14b.2 | open |
| Who holds the GCP billing account? | someone must own the budget alert and the teardown | proposed: the owner | E14b.1 | open |

## CI/CD
| Question | Why it matters | Default | Needed by | Status |
|---|---|---|---|---|
| The GitHub remote and its owner | CI, tags and pushes need a place | documented: the organization `paper-trading-platform`, five private repos ([ADR-015](decisions/ADR-015-domain-repos-with-umbrella.md)) | done | decided: ADR-015 |
| Branch protection (status checks only) | keeps `main` runnable | documented: not enforceable on private repos on the free plan; the local pre-commit hook is the guard ([context](context.md)) | revisit if the plan changes | decided: context.md |
| Are images built in CI? | decides whether the cluster pulls from a registry | proposed: no, images are built locally until E14a | E14a.1 to E14a.3 | open |
| Where do CI secrets live? | secrets must never be committed or logged | proposed: GitHub Actions repository secrets; none are needed so far (E0.6 uses none) | the first WP that needs one (E14b.3 pushes images) | open |
| How does CI see the private domain repos? | the docs check cannot clone them with the job token | documented: links into them are written `repo-name:path`, and CI checks only this repo ([E0.6](../wp/E0.6.md)) | done | decided: E0.6 |
| How does a domain repo's CI read the private pp-platform (its pinned contracts)? | the job token cannot read other private repos | documented: a read-only fine-grained token stored as the organization secret `CONTRACTS_READ_TOKEN`, used by a tag clone ([contracts README](../../contracts/README.md)); the owner creates the secret | the domain-repo CI WPs (E0.6-md, E0.6-tr, E0.6-ie, E0.6-web) | decided: E0.10 (owner 2026-11-10); the secret is still to be created |
| Are contract release bundles with checksums needed? | integrity against a moved tag, and offline use | documented: not built; the tag is the release ([E0.10](../wp/E0.10.md)) | when services pin different releases, or integrity matters | open (deferred, owner 2026-11-10) |

## Operations
| Question | Why it matters | Default | Needed by | Status |
|---|---|---|---|---|
| How are secrets provided in kind? | `.env` does not exist inside the cluster | proposed: Kubernetes Secrets created by the cluster script from the untracked `.env` | E14a.4 | open |
| How do migrations run in kind? | schemas must exist before a service starts | documented: as Kubernetes Jobs, as are the topics ([build roadmap](../roadmap/build-roadmap.md), E14a.5) | E14a.5 | open |
| How are logs read? | debugging without a log stack | proposed: `make logs` (compose) and `kubectl logs` (kind); no log stack | E14a.6 | open |

## Team
| Question | Why it matters | Default | Needed by | Status |
|---|---|---|---|---|
| Teammates' names, OSes and preferred agents | tooling and paths differ per OS; the kit copies must load in each agent | none yet: owner fills in. Known: the owner uses Windows 11 with Git Bash and PowerShell; the invitation for OleksiiIzv to team core is pending | the start of Layer 1 lanes | open |
| Who takes which lane? | Layer 1 has four parallel lanes | none yet: owner fills in | the start of Layer 1 | open |

## Data
| Question | Why it matters | Default | Needed by | Status |
|---|---|---|---|---|
| Which months and symbols does the demo replay? | dataset size, replay length, demo story | decided 2026-11-15 (owner, after the real E2a.8 run, recorded in [E2a.8](../wp/E2a.8.md)): plan A, Binance spot aggregate trades, **10 symbols first** (BTCUSDT, ETHUSDT, BNBUSDT, SOLUSDT, XRPUSDT, DOGEUSDT, ADAUSDT, AVAXUSDT, LINKUSDT, TRXUSDT), every trade (no sampling), the last 12 full months (2025-11 to 2026-10, so every file is in microseconds); more symbols are later downloads of the same kind. The replay plays a window, not the whole year | E2a.3, E15.4 | decided: E2a.8 Result |
| Which data plan (A Binance, B Alpaca, C bars, D synthetic)? | decides which adapter WP Layer 1 builds | documented: the E2a.8 report's recommendation; plan D (E2a.5) is built regardless ([Layer 1 plan](../wp/layer-1-plan.md)) | E2a.2 to E2a.4 | open |
| Replay time model | retention, `final` and "now" for replayed history | documented: the replay clock | E3.1, E4.4, E11.3 | decided: [ADR-017](decisions/ADR-017-replay-clock.md) |
| May Binance data be used in a course project? | licensing of the replayed prices | none yet: owner decides. The download script is run by the owner, because an agent sandbox may not reach the host (E2a.3) | E2a.3 | open |

## Service internals carried over
| Question | Why it matters | Default | Needed by | Status |
|---|---|---|---|---|
| How do the ledger's internal endpoints authenticate the order engine? | not routing them through the gateway is not enough, because any container on the compose network can reach them | proposed: a separate internal port plus a shared token from the environment. Other option from the ledger notes: a service JWT (`trading:ledger/AGENTS.md`) | E6.10 | open |
| Where does the leaderboard get the equity of all accounts at one price snapshot? | E8.1 is per account only, so no ledger WP provides it | proposed: a ledger WP for a bulk internal endpoint first (`trading:leaderboard/AGENTS.md`) | E10.3 | open |
| Which guard stops overspending: row lock, isolation level or version column? | parallel orders must never push cash below zero | proposed: a row lock with raw SQL, as the constitution's .NET stance allows | E6.12 | open |

## Deliverable
| Question | Why it matters | Default | Needed by | Status |
|---|---|---|---|---|
| What sections must the graded document have? | E15 is never cut | none yet: taken from the requirements document when the owner adds it ([requirements](../requirements/README.md)) | E15.5 | open |
| The video's length and format | the storyboard depends on it | none yet: owner decides | E15.5 | open |
