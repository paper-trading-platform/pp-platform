# CI

GitHub Actions for the umbrella repo (E0.6). Each domain repo gets its own workflows later (E0.6-md, E0.6-tr, E0.6-ie, E0.6-web).

| Workflow | Runs when | Same check locally |
|---|---|---|
| `ci-contracts.yml` | a pull request or a push to `main` touches `contracts/` or this workflow | `npm ci` in `contracts/`, then `make -C contracts lint test` |
| `ci-deploy.yml` | the same, for `deploy/` | copy `deploy/compose/.env.example` to `deploy/compose/.env`, then `make -C deploy up`, `make -C deploy lint test`, and `make -C deploy down` |
| `ci-e2e-smoke.yml` | the same, for `tools/e2e-smoke/` | `make -C tools/e2e-smoke lint test` |
| `ci-sse-swarm.yml` | the same, for `tools/sse-swarm/` | `make -C tools/sse-swarm lint test` |
| `ci-load-rest.yml` | the same, for `tools/load-rest/` | `make -C tools/load-rest lint test` (k6 and node as pinned images, needs Docker) |
| `ci-docs.yml` | every pull request and every push to `main` | `make docs`. Links into the domain repos are written as `repo-name:path`, because CI can see only this repo (the domain repos are private) |
| `ci-secrets.yml` | every pull request and every push to `main` | [gitleaks](https://github.com/gitleaks/gitleaks) `v8.30.1` (MIT) on the commits in that pull request or push |

Third-party actions are pinned to a commit SHA. The comment after the pin is the release tag. The secrets job downloads the gitleaks command-line scanner and checks its sha256. The gitleaks GitHub Action is not used: its license is a commercial end-user agreement, not MIT.

Node comes from `contracts/.nvmrc`. Go comes from `tools/e2e-smoke/go.mod`. The npm cache is keyed by `contracts/package-lock.json`. The smoke module has no dependencies, so its job does not use a Go build cache; the swarm's job (Go from `tools/sse-swarm/go.mod`) caches by `tools/sse-swarm/go.sum`.
