# deploy/: dev stack, local Kubernetes, cloud

How the system runs: the docker-compose dev stack (E0.4), the local kind cluster (E14a), and the optional GCP deployment (E14b). The root [AGENTS.md](../AGENTS.md) and the [constitution](../docs/CONSTITUTION.md) apply.

## Goal
One command brings up everything on any team member's machine: `make up` for compose, `make k8s-up` for kind. Health checks prove it is really up.

## Strategy
- **Compose first, kind later.** Layers 0 to 4 run on compose. Layer 5 moves the same images to kind with Kustomize. GCP is Extended scope only.
- **Health checks are the acceptance test.** "It starts" is not done. Every dependency has a health check, and `make up` waits until all are green.
- **Infrastructure only.** Services own their Dockerfiles (each in its own folder, E14a.1 to E14a.3). This folder references the images and wires them together.
- **Local and free.** No paid services before E14b, and E14b comes with a budget alert and a single-command teardown.

## Planned layout
```
deploy/
  compose/      docker-compose.yml: Kafka (one broker), Postgres x2, TimescaleDB, Valkey, SeaweedFS; topic and bucket init; profiles (E0.4, E13.2 metrics profile). Services: [ADR-011](../docs/agent/decisions/ADR-011-dev-stack-services.md)
  k8s/          kind cluster script, Kustomize base and local overlay, dependency manifests, migration and topic jobs (E14a.4 to E14a.6)
  terraform/    GCP network, registry, GKE Autopilot, data services; gcp overlay (E14b, Extended)
  Makefile
```

## Work packages
| WP | Title | Needs |
|---|---|---|
| E0.4 ★ | Compose stack ([spec](../docs/wp/E0.4.md)) | E0.1, E0.3 |
| E0.24 | The ledger in the application profile, one market order in `test-app` ([spec](../docs/wp/E0.24.md)) | E14a.2, E17.4, E12.6 |
| E13.2 | Prometheus and Grafana compose profile (Extended) | E2.6, E3.2, E5.3 |
| E14a.4 | kind cluster and base manifests | E14a.1 to E14a.3 |
| E14a.5 | Dependencies in the cluster | E14a.4 |
| E14a.6 ★ | Local overlay and smoke test | E14a.5, E0.8 |
| E14b.1 to E14b.4 | GCP project, data services, overlay, budget and teardown (Extended) | E14a |
| E17.1a | Compacted `instrument-status` topic: `cleanup.policy` at create, in place for existing topics, checked by verify ([spec](../docs/wp/E17.1a.md)) | E0.4, E17.1 |

Details: [build roadmap](../docs/roadmap/build-roadmap.md) (E0, E14a, E14b).

## Folder rules
- Image tags are pinned (no `latest`). Ports, volumes and topic names come from `contracts/` where they are defined there.
- Secrets come from untracked `.env` files and are never written into manifests. `.env.example` lists the names.
- Ask the owner before starting the stack or the cluster from an agent session. It is long-running and heavy.
- Use the services and licenses from [ADR-011](../docs/agent/decisions/ADR-011-dev-stack-services.md): Apache Kafka, Postgres, TimescaleDB (TSL accepted), Valkey (not Redis), SeaweedFS (not MinIO). Record each pinned image and its license in the WP Result.

- Scripts follow [Scripts in conventions](../docs/agent/conventions.md): `check.sh` is only a checklist; the real checks live in `compose/init/*.sh verify` and `compose/checks/*.sql`. Add a new check there, not as another inline pipeline in `check.sh`. When the checks outgrow shell (parsing, many conditions), move them to a Python or Go test in this folder with a Makefile target, and record why in the WP.

## Gate
`make test`: runs `test-unit` first (the topic script's unit checks, no Docker, E17.1a), then `docker compose config` validates. From E0.4 on, it also checks that `make up` reaches all-healthy and that the topics exist (and their cleanup policy, E17.1a). `make test-unit` alone needs no Docker.

## Pitfalls
- Health checks that only test "the port is open" pass while Kafka is still electing a controller.
- Two Postgres instances on the same host port. TimescaleDB is a separate instance from the service Postgres instances.
- Windows line endings in shell scripts break containers. `.gitattributes` forces LF.
