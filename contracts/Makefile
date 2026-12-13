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

# Invalid instrument seed samples (E0.14), each with the reason the validator must report.
INSTRUMENT_MANIFEST := ticks/samples/valid/manifest.json

# OpenAPI files linted and checked by `make openapi` (E0.5); names match redocly.yaml `apis`.
OPENAPI_APIS := auth market-data ledger ledger-internal admin-replay admin-users admin-instruments stream

.PHONY: test lint generate-samples openapi instruments check-pins

generate-samples:
	@node ticks/generate-samples.mjs

test:
	@node ticks/validate.mjs ticks/samples/valid
	@node ticks/validate.mjs ticks/samples/valid-small-decimals
	@set -e; \
	for case in $(INVALID_CASES); do \
		case $$case in \
			wrong-header) expected="header must";; \
			unsorted-rows) expected="not sorted";; \
			seq-gap|seq-not-restart) expected="seq gap";; \
			price-9-decimals|price-zero|price-negative) expected="price must";; \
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
	@$(MAKE) --no-print-directory instruments
	@node --test release/*.test.mjs
	@$(MAKE) --no-print-directory openapi
	@node redis/validate.mjs

# Instrument seed file (E0.14): the valid sample passes (and covers every tick sample symbol), each invalid one fails with its reason.
instruments:
	@node instruments/validate.mjs instruments/samples/valid/instruments.json --manifest $(INSTRUMENT_MANIFEST)
	@set -e; \
	for case in duplicate-symbol unsorted ticksize-number unknown-field ticksize-zero missing-symbol; do \
		case $$case in \
			duplicate-symbol) expected="duplicate symbol";; \
			unsorted) expected="not sorted";; \
			ticksize-number) expected="must be string";; \
			unknown-field) expected="must NOT have additional properties";; \
			ticksize-zero) expected="must be > 0";; \
			missing-symbol) expected="no instrument entry";; \
		esac; \
		if output="$$(node instruments/validate.mjs instruments/samples/invalid/$$case.json --manifest $(INSTRUMENT_MANIFEST) 2>&1)"; then \
			echo "instruments $$case unexpectedly passed"; exit 1; \
		elif ! printf '%s\n' "$$output" | grep -Fq "$$expected"; then \
			echo "instruments $$case did not report '$$expected': $$output"; exit 1; \
		fi; \
	done; \
	echo "all invalid instrument samples rejected"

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
	@node --check redis/validate.mjs
	@node --check ticks/validate.mjs
	@node --check events/validate.mjs
	@node --check instruments/validate.mjs
	@node --check openapi/check.mjs
	@node --check release/check-pins.mjs

# Every domain repo's contracts.version must be one exact `contracts/vX.Y.Z` naming an existing tag (E0.10).
check-pins:
	@node release/check-pins.mjs
