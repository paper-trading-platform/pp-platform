# REST load scripts (E13.4). k6 runs only as the unmodified grafana/k6 image (ADR-019 point 4);
# the offline stub runs in node:26 with plain node:http. Nothing is installed on the host.
.PHONY: test lint bars orders

# Pinned by version and digest (pulled and checked on 2026-12-31; see README.md).
K6_IMAGE ?= grafana/k6:v2.4.0@sha256:3d8e5c7f1d53ec59408c2ffbd9943602a0985ffcbd4a2430ec00f3ffca89796e
NODE_IMAGE ?= node:26@sha256:f8e5d4bb28fa55c74f1345166a082a10b7c68f22304350c1ce0d18358ae94996
RESULTS_DIR ?= results
BASE_URL ?= http://localhost:8088
UID_GID := $(shell id -u):$(shell id -g)
export BASE_URL RESULTS_DIR

# Only the names are passed through (docker reads the values from this environment).
K6_ENV = -e BASE_URL -e RATE -e DURATION -e PREALLOCATED_VUS -e MAX_VUS -e SYMBOLS -e SYMBOL \
  -e LIMIT -e QTY -e USERS -e RESULTS_DIR -e I_UNDERSTAND_THIS_LOADS_A_STACK

test:
	NODE_IMAGE="$(NODE_IMAGE)" K6_IMAGE="$(K6_IMAGE)" ./test/run.sh

lint:
	docker run --rm -v "$(CURDIR)":/scripts:z -w /scripts "$(K6_IMAGE)" inspect bars.js >/dev/null
	docker run --rm -v "$(CURDIR)":/scripts:z -w /scripts "$(K6_IMAGE)" inspect orders.js >/dev/null
	docker run --rm --user "$(UID_GID)" -v "$(CURDIR)":/w:ro,z -w /w "$(NODE_IMAGE)" node --check stub/server.js
	docker run --rm --user "$(UID_GID)" -v "$(CURDIR)":/w:ro,z -w /w "$(NODE_IMAGE)" node --check test/check-summary.mjs
	@echo "lint: ok"

bars:
	mkdir -p "$(RESULTS_DIR)"
	docker run --rm --network host --user "$(UID_GID)" $(K6_ENV) \
	  -v "$(CURDIR)":/scripts:z -w /scripts "$(K6_IMAGE)" run bars.js

orders:
	mkdir -p "$(RESULTS_DIR)"
	docker run --rm --network host --user "$(UID_GID)" $(K6_ENV) \
	  -v "$(CURDIR)":/scripts:z -w /scripts "$(K6_IMAGE)" run orders.js
