# Local dependency stack (E0.4).
COMPOSE := docker compose --env-file compose/.env -f compose/docker-compose.yml -f compose/docker-compose.local.yml
HEALTHY_SERVICES := kafka pg-auth pg-ledger timescale valkey seaweedfs
INIT_SERVICES := kafka-init seaweedfs-init

.PHONY: test lint up down ps logs nuke require-env

require-env:
	@test -f compose/.env || { echo "missing compose/.env; copy compose/.env.example to compose/.env and set local passwords"; exit 1; }

test: require-env
	@$(COMPOSE) config -q
	@sh compose/check.sh

lint:
	@$(MAKE) --no-print-directory test

up: require-env
	@$(COMPOSE) up -d --wait $(HEALTHY_SERVICES)
	@$(COMPOSE) up -d --no-deps $(INIT_SERVICES)
	@$(COMPOSE) wait $(INIT_SERVICES)

down: require-env
	@$(COMPOSE) down

ps: require-env
	@$(COMPOSE) ps

logs: require-env
	@$(COMPOSE) logs --tail=200

nuke: require-env
	@printf '%s' 'Delete all local compose volumes? [y/N] '; \
	read answer; \
	test "$$answer" = y || test "$$answer" = Y || { echo "nuke cancelled"; exit 1; }; \
	$(COMPOSE) down --volumes --remove-orphans
