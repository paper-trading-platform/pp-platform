# Root entry points. Each folder owns its own targets; this file only fans out.
FOLDERS := contracts deploy tools/dataset-prep services/ingestion services/tick-writer services/stream-gateway services/order-engine services/auth services/gateway services/market-data-api services/ledger services/leaderboard services/ml web/dashboard

.PHONY: up down test lint $(FOLDERS)

up:
	@echo "make up: the compose stack arrives with E0.4 (deploy/compose)"

down:
	@echo "make down: arrives with E0.4"

test:
	@set -e; for d in $(FOLDERS); do $(MAKE) --no-print-directory -C $$d test; done

lint:
	@set -e; for d in $(FOLDERS); do $(MAKE) --no-print-directory -C $$d lint; done
