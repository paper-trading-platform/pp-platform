# End-to-end smoke test (E0.8). Unit tests stay off the network; e2e talks to a running stack.
.PHONY: test lint e2e

test:
	go test -race ./internal/...

lint:
	@out="$$(gofmt -l .)"; \
	if [ -n "$$out" ]; then \
		printf '%s\n' "$$out"; \
		echo "gofmt would change the files above"; \
		exit 1; \
	fi
	go vet ./...
	go vet -tags e2e .

e2e:
	go test -tags e2e -run TestSmoke -v .
