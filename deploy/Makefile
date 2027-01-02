# Local dependency stack (E0.4).
COMPOSE := docker compose --env-file compose/.env -f compose/docker-compose.yml -f compose/docker-compose.local.yml
# The application profile (E0.15) is a third file on top of the two above.
COMPOSE_APP := $(COMPOSE) -f compose/docker-compose.app.yml
APP_SERVICES := tick-writer market-data-api ingestion auth ledger gateway stream-gateway dashboard
HEALTHY_SERVICES := kafka pg-auth pg-ledger timescale valkey seaweedfs
INIT_SERVICES := kafka-init seaweedfs-init

.PHONY: test test-unit lint up down ps logs nuke require-env demo-data up-app test-app app-secrets

require-env:
	@test -f compose/.env || { echo "missing compose/.env; copy compose/.env.example to compose/.env and set local passwords"; exit 1; }

# Unit checks need no Docker and no broker (E17.1a); they run first.
test-unit:
	@sh compose/tests/kafka-topics.sh

test: test-unit require-env
	@$(COMPOSE) config -q
	@$(COMPOSE_APP) config -q
	@sh compose/check.sh

lint:
	@$(MAKE) --no-print-directory test

up: require-env
	@$(COMPOSE) up -d --wait $(HEALTHY_SERVICES)
	@$(COMPOSE) up -d --no-deps $(INIT_SERVICES)
	@$(COMPOSE) wait $(INIT_SERVICES)

# `down` stops everything, the application profile included (volumes stay: ticks survive a restart).
down: require-env
	@$(COMPOSE_APP) down

ps: require-env
	@$(COMPOSE_APP) ps

logs: require-env
	@$(COMPOSE_APP) logs --tail=200

# A small seeded dataset for the demo: 3 symbols, 1 UTC day, fixed seed, and its instruments.json (E2a.5, E2a.7). data/ is gitignored.
# Skipped when it is already there. Needs uv (https://docs.astral.sh/uv/).
DEMO_DATASET ?= demo-synth
demo-data:
	@if [ -f ../data/datasets/$(DEMO_DATASET)/manifest.json ]; then 		echo "demo-data: data/datasets/$(DEMO_DATASET) exists, nothing to do"; 	else 		cd ../market-data/dataset-prep && 		uv run dataset-prep synth --seed 7 --symbols BTCUSDT,ETHUSDT,SOLUSDT --start 2026-01-02 --days 1 --rate 0.2 --out ../../data/datasets/$(DEMO_DATASET) && 		uv run dataset-prep instruments from-dataset ../../data/datasets/$(DEMO_DATASET); 	fi

# The dependency stack, the demo data, then the services; `up -d --wait` returns when everything is healthy or completed.
up-app: require-env up demo-data app-secrets
	@$(COMPOSE_APP) up -d --build --wait $(APP_SERVICES)

# The signing key and the first admin for auth (E0.19), written to compose/.env (gitignored) only where missing; nothing is printed.
app-secrets: require-env
	@sh compose/app-secrets.sh

test-app: require-env
	@sh compose/checks/app.sh

nuke: require-env
	@printf '%s' 'Delete all local compose volumes? [y/N] '; \
	read answer; \
	test "$$answer" = y || test "$$answer" = Y || { echo "nuke cancelled"; exit 1; }; \
	$(COMPOSE_APP) down --volumes --remove-orphans
