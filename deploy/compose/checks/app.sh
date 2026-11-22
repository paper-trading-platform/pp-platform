#!/bin/sh
# Acceptance check for the application profile (E0.15), run by `make -C deploy test-app` after `make -C deploy up-app`.
# It reads real data, not only health: ticks in the table, bars in the view, a price in Valkey, and the API and the dashboard
# answering with it. Each wait polls with a deadline (the replay has to have produced something); nothing sleeps for ordering.
set -eu

here=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
env_file="$here/.env"
[ -f "$env_file" ] || { echo "missing compose/.env" >&2; exit 1; }
# the ports and the dataset come from compose/.env when set there, else from the compose file's defaults
get() { sed -n "s/^$1=//p" "$env_file" | tail -n 1 | tr -d '\r'; }
API_PORT=$(get MARKET_DATA_API_PORT); API_PORT=${API_PORT:-8080}
DASH_PORT=$(get DASHBOARD_PORT); DASH_PORT=${DASH_PORT:-8088}
DATASET=$(get REPLAY_DATASET); DATASET=${DATASET:-demo-synth}
DEADLINE=${APP_CHECK_DEADLINE:-60}

compose() {
  docker compose --env-file "$env_file" -f "$here/docker-compose.yml" -f "$here/docker-compose.local.yml" -f "$here/docker-compose.app.yml" "$@"
}
ok() { printf 'OK   %s\n' "$*"; }
fail() { printf 'FAIL %s\n' "$*" >&2; exit 1; }

psql_ticks() { compose exec -T timescale psql -U postgres -d ticks -tA -c "$1" | tr -d '\r'; }

# wait_for "what" command...: runs the command until it succeeds, for at most DEADLINE seconds
wait_for() {
  what=$1; shift
  end=$(( $(date +%s) + DEADLINE ))
  until "$@" >/dev/null 2>&1; do
    [ "$(date +%s)" -lt "$end" ] || fail "$what (not within ${DEADLINE}s)"
  done
}

manifest="$here/../../data/datasets/$DATASET/manifest.json"
[ -f "$manifest" ] || fail "dataset $DATASET not found: run make -C deploy demo-data"
symbols=$(sed -n 's/.*"symbol": *"\([A-Z0-9]*\)".*/\1/p' "$manifest" | sort -u)
[ -n "$symbols" ] || fail "no symbols in $manifest"
total=$(sed -n 's/.*"rows": *\([0-9]*\).*/\1/p' "$manifest" | awk '{s += $1} END {print s}')

# 1. every app service is up (migrations completed, the rest healthy)
states=$(compose ps --all --format '{{.Service}}|{{.State}}|{{.Health}}|{{.ExitCode}}')
for svc in tick-writer-migrate market-data-api-migrate; do
  printf '%s\n' "$states" | grep -qx "$svc|exited||0" || fail "$svc did not complete (found: $(printf '%s\n' "$states" | grep "^$svc|" || echo none))"
  ok "$svc completed"
done
for svc in tick-writer market-data-api ingestion dashboard; do
  printf '%s\n' "$states" | grep -qx "$svc|running|healthy|0" || fail "$svc is not running and healthy (found: $(printf '%s\n' "$states" | grep "^$svc|" || echo none))"
  ok "$svc is healthy"
done

# 2. the replay produced real data for every demo symbol
for sym in $symbols; do
  wait_for "bars_1m has no rows for $sym" sh -c "[ \"\$(docker compose --env-file '$env_file' -f '$here/docker-compose.yml' -f '$here/docker-compose.local.yml' -f '$here/docker-compose.app.yml' exec -T timescale psql -U postgres -d ticks -tA -c \"SELECT count(*) FROM bars_1m WHERE symbol = '$sym'\" | tr -d '\\r')\" -gt 0 ]"
  ok "bars_1m has rows for $sym"
  wait_for "price:latest:$sym does not exist in Valkey" sh -c "[ \"\$(docker compose --env-file '$env_file' -f '$here/docker-compose.yml' -f '$here/docker-compose.local.yml' -f '$here/docker-compose.app.yml' exec -T valkey valkey-cli EXISTS price:latest:$sym | tr -d '\\r')\" = 1 ]"
  ok "price:latest:$sym exists"
done

# 3. the API answers with it, directly and through the dashboard's proxy
first=$(printf '%s\n' "$symbols" | head -n 1)
prefix=$(printf '%s' "$first" | cut -c1-3)
for sym in $symbols; do
  curl -fsS "http://localhost:$API_PORT/instruments?q=$sym" | grep -q "\"symbol\":\"$sym\"" || fail "GET /instruments?q=$sym does not list $sym"
done
ok "GET /instruments?q=<symbol> lists every demo symbol"
curl -fsS "http://localhost:$API_PORT/instruments?q=$prefix" | grep -q "\"symbol\":\"$first\"" || fail "GET /instruments?q=$prefix does not list $first"
wait_for "GET /instruments/$first/bars?interval=1m has no bar" sh -c "curl -fsS 'http://localhost:$API_PORT/instruments/$first/bars?interval=1m' | grep -q '\"start\"'"
ok "GET /instruments/$first/bars?interval=1m returns a bar"
[ "$(curl -s -o /dev/null -w '%{http_code}' "http://localhost:$DASH_PORT/")" = 200 ] || fail "the dashboard does not answer 200 on /"
curl -fsS "http://localhost:$DASH_PORT/api/market-data/instruments?q=$first" | grep -q "\"symbol\":\"$first\"" || fail "the dashboard's /api/market-data/instruments does not reach the API"
ok "the dashboard serves / and proxies /api/market-data/"

# 4. the replay is idempotent: no duplicate tick, and never more rows than the dataset has (equal once the replay has finished)
dups=$(psql_ticks "SELECT count(*) - count(DISTINCT (symbol, ts, seq)) FROM ticks")
[ "$dups" = 0 ] || fail "$dups duplicated ticks"
rows=$(psql_ticks "SELECT count(*) FROM ticks WHERE symbol IN ($(printf '%s\n' "$symbols" | sed "s/.*/'&'/" | paste -sd, -))")
[ "$rows" -le "$total" ] || fail "the table has $rows ticks of the demo symbols, the dataset only has $total"
status=$(compose exec -T ingestion wget -qO- http://127.0.0.1:8081/status 2>/dev/null | tr -d '\r' || true)
case "$status" in
  *'"stopped"'*) [ "$rows" -eq "$total" ] || fail "the replay finished but the table has $rows of $total ticks" ;;
esac
ok "no duplicate ticks; $rows of $total rows of the dataset stored so far"

# 5. the replay's control API is not published on a host port
ing=$(compose ps -q ingestion)
[ -n "$ing" ] || fail "no ingestion container"
published=$(docker inspect --format '{{json .NetworkSettings.Ports}}' "$ing" | grep -c '"HostPort"' || true)
[ "$published" = 0 ] || fail "ingestion publishes a host port"
ok "ingestion publishes no host port"
