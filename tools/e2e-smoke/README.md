# tools/e2e-smoke

Go end-to-end smoke test of the running platform (E0.8).

`make test` runs the unit tests. `make lint` runs gofmt and go vet. `make e2e` runs the smoke test against the gateway named by the environment (see `.env.example`). It does not start the stack. Until Layer 3 it fails at the first missing step.

Scope, strategy and the gate are in [AGENTS.md](AGENTS.md). Project-wide rules: [constitution](../../docs/CONSTITUTION.md).
