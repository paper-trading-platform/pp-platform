# SSE client swarm (E13.3). Unit tests stay off the network; the real run needs a stack (see README.md).
.PHONY: test lint build

test:
	go test -race ./...

lint:
	@out="$$(gofmt -l .)"; \
	if [ -n "$$out" ]; then \
		printf '%s\n' "$$out"; \
		echo "gofmt would change the files above"; \
		exit 1; \
	fi
	go vet ./...

build:
	go build -o bin/sse-swarm ./cmd/sse-swarm
