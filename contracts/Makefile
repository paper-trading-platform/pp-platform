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

.PHONY: test lint generate-samples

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

lint:
	@node --check ticks/validate.mjs
	@node --check events/validate.mjs
