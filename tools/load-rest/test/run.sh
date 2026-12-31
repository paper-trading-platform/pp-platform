#!/usr/bin/env bash
# Offline test of the load scripts (E13.4): the stub runs in a node:26 container, both
# scripts run for a few seconds against it in the grafana/k6 container, and the summaries
# are checked. Nothing here touches the dev stack. Every container started here is removed.
set -euo pipefail

cd "$(dirname "$0")/.."

NODE_IMAGE="${NODE_IMAGE:?set by the Makefile}"
K6_IMAGE="${K6_IMAGE:?set by the Makefile}"
STUB_PORT="${STUB_PORT:-18080}"
STUB_NAME="load-rest-stub-$$"
BASE="http://127.0.0.1:${STUB_PORT}"
OUT="results/test"
UID_GID="$(id -u):$(id -g)"

cleanup() {
  docker rm -f "$STUB_NAME" >/dev/null 2>&1 || true
}
trap cleanup EXIT

mkdir -p "$OUT"
rm -f "$OUT"/*.json

fail() { echo "load-rest test: $*" >&2; exit 1; }

docker run -d --rm --name "$STUB_NAME" --network host \
  -e STUB_PORT="$STUB_PORT" -e STUB_HOST=127.0.0.1 \
  -v "$PWD/stub":/stub:ro,z -w /stub "$NODE_IMAGE" node server.js >/dev/null

# Wait until the stub answers /healthz (a deadline, not a sleep).
ready=0
for _ in $(seq 1 60); do
  # the stub's own /healthz body, not just an open port (another process on the port would not answer this)
  if docker run --rm --network host "$NODE_IMAGE" node -e "fetch('http://127.0.0.1:${STUB_PORT}/healthz').then(r=>r.json()).then(b=>process.exit(b.status==='ok'?0:1)).catch(()=>process.exit(1))" 2>/dev/null; then
    ready=1
    break
  fi
  sleep 0.5
done
[ "$ready" = 1 ] || { docker logs "$STUB_NAME" >&2 || true; fail "the stub did not start on port ${STUB_PORT}"; }

k6() {
  docker run --rm --network host --user "$UID_GID" \
    -e BASE_URL -e RATE -e DURATION -e PREALLOCATED_VUS -e MAX_VUS -e SYMBOLS -e LIMIT -e QTY -e SYMBOL \
    -e USERS -e RESULTS_DIR -e I_UNDERSTAND_THIS_LOADS_A_STACK \
    -v "$PWD":/scripts:z -w /scripts "$K6_IMAGE" "$@"
}

echo "== the stub answers the way the scripts need (401, 400, 422, 201, replay)"
docker run --rm --network host --user "$UID_GID" -v "$PWD/test":/t:ro,z -w /t "$NODE_IMAGE" \
  node stub-contract.mjs "$BASE" || fail "the stub gives a wrong answer (see above)"

echo "== bars against the stub"
BASE_URL="$BASE" RATE=5 DURATION=5s PREALLOCATED_VUS=5 MAX_VUS=20 RESULTS_DIR="$OUT" \
  k6 run bars.js || fail "bars.js exited non-zero (a check, a threshold or the script)"

echo "== orders against the stub"
BASE_URL="$BASE" RATE=2 DURATION=5s USERS=2 PREALLOCATED_VUS=2 MAX_VUS=10 RESULTS_DIR="$OUT" \
  k6 run orders.js || fail "orders.js exited non-zero (a check, a threshold or the script)"

echo "== the guard refuses a non-local host without the switch"
for target in http://example.com http://localhost.evil.com http://0x7f000001 http://134744072 http://user@example.com; do
  if BASE_URL="$target" RATE=1 DURATION=1s RESULTS_DIR="$OUT" k6 run bars.js >"$OUT/guard.log" 2>&1; then
    fail "bars.js started against $target without the switch"
  fi
  grep -qi "refus\|must be an origin" "$OUT/guard.log" || fail "the guard did not refuse $target (see $OUT/guard.log)"
done
echo "   refused, as it should"

echo "== summaries have p50, p95, p99 and no failed check"
ls "$OUT"/bars-*.json >/dev/null 2>&1 || fail "no bars summary was written under $OUT"
ls "$OUT"/orders-*.json >/dev/null 2>&1 || fail "no orders summary was written under $OUT"
docker run --rm --user "$UID_GID" -v "$PWD/test":/t:ro,z -v "$PWD/$OUT":/r:ro,z -w /t "$NODE_IMAGE" \
  sh -c 'node check-summary.mjs /r/bars-*.json /r/orders-*.json' || fail "a summary is missing p50/p95/p99 or has a failed check"

echo "load-rest test: ok"
