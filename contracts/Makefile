INVALID_CASES := \
	wrong-header \
	unsorted-rows \
	seq-gap \
	seq-not-restart \
	price-9-decimals \
	price-zero \
	symbol-mismatch \
	row-outside-day \
	wrong-sha256 \
	manifest-row-count \
	missing-file

# OpenAPI files linted and checked by `make openapi` (E0.5); names match redocly.yaml `apis`.
OPENAPI_APIS := auth market-data ledger ledger-internal admin-replay stream

.PHONY: test lint generate-samples openapi check-pins

generate-samples:
	@node ticks/generate-samples.mjs

test:
	@node ticks/validate.mjs ticks/samples/valid
	@set -e; \
	for case in $(INVALID_CASES); do \
		case $$case in \
			wrong-header) expected="header must";; \
			unsorted-rows) expected="not sorted";; \
			seq-gap|seq-not-restart) expected="seq gap";; \
			price-9-decimals|price-zero) expected="price must";; \
			symbol-mismatch) expected="symbol must";; \
			row-outside-day) expected="outside the file";; \
			wrong-sha256) expected="sha256 does not match";; \
			manifest-row-count) expected="rows does not match";; \
			missing-file) expected="file is missing";; \
		esac; \
		if output="$$(node ticks/validate.mjs ticks/samples/invalid/$$case 2>&1)"; then \
			echo "$$case unexpectedly passed"; exit 1; \
		elif ! printf '%s\n' "$$output" | grep -Fq "$$expected"; then \
			echo "$$case did not report '$$expected': $$output"; exit 1; \
		fi; \
	done; \
	echo "all invalid tick datasets rejected"
	@node events/validate.mjs
	@node --test release/*.test.mjs
	@$(MAKE) --no-print-directory openapi

# Strict lint (every rule an error, examples validated against their schemas), then two bundles per
# API for the structural checks in openapi/check.mjs: dereferenced, and with refs kept (.raw.json).
openapi:
	@npx --no-install redocly lint --format=summary
	@mkdir -p openapi/.build
	@set -e; for api in $(OPENAPI_APIS); do \
		npx --no-install redocly bundle $$api --dereferenced --ext json -o openapi/.build/$$api.json >/dev/null 2>&1; \
		npx --no-install redocly bundle $$api --ext json -o openapi/.build/$$api.raw.json >/dev/null 2>&1; \
	done
	@node openapi/check.mjs

lint:
	@node --check ticks/validate.mjs
	@node --check events/validate.mjs
	@node --check openapi/check.mjs
	@node --check release/check-pins.mjs

# Every domain repo's contracts.version must be one exact `contracts/vX.Y.Z` naming an existing tag (E0.10).
check-pins:
	@node release/check-pins.mjs
