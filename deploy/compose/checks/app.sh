#!/bin/sh
# Acceptance check for the application profile (E0.15, E0.19), run by `make -C deploy test-app` after `make -C deploy up-app`.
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
GW_PORT=$(get GATEWAY_PORT); GW_PORT=${GW_PORT:-8089}
ADMIN_EMAIL=$(get ADMIN_EMAIL)
ADMIN_PASSWORD=$(get ADMIN_PASSWORD)
DEADLINE=${APP_CHECK_DEADLINE:-60}
GW="http://localhost:$GW_PORT"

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
for svc in tick-writer-migrate market-data-api-migrate auth-migrate; do
  printf '%s\n' "$states" | grep -qx "$svc|exited||0" || fail "$svc did not complete (found: $(printf '%s\n' "$states" | grep "^$svc|" || echo none))"
  ok "$svc completed"
done
for svc in tick-writer market-data-api ingestion auth gateway dashboard; do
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

# ---- auth and the gateway (E0.19): real answers through the gateway ----
[ -n "$ADMIN_EMAIL" ] && [ -n "$ADMIN_PASSWORD" ] || fail "ADMIN_EMAIL and ADMIN_PASSWORD are not in compose/.env: run make -C deploy app-secrets"

# the value of a string field of a flat JSON body on stdin
json_field() { sed -n "s/.*\"$1\":\"\([^\"]*\)\".*/\1/p" | head -n 1; }
# code METHOD URL [curl options...]: the HTTP status only
code() { m=$1; u=$2; shift 2; curl -s -o /dev/null -w '%{http_code}' -X "$m" "$@" "$u"; }
json='Content-Type: application/json'
# the status of a saved header file (its first line)
status_of() { sed -n '1s/[^ ]* \([0-9]*\).*/\1/p' "$1" | tr -d '\r'; }

# 6. the gateway is alive, and says which backends are not (the ledger is not built yet)
[ "$(code GET "$GW/healthz")" = 200 ] || fail "the gateway's /healthz is not 200"
health=$(curl -s "$GW/health")
[ "$(code GET "$GW/health")" = 503 ] || fail "the gateway's /health should be 503 while the ledger is missing: $health"
for name in auth market-data ingestion; do
  printf '%s' "$health" | grep -q "\"$name\":\"up\"" || fail "/health does not say $name is up: $health"
done
printf '%s' "$health" | grep -q '"ledger":"down"' || fail "/health does not say the ledger is down: $health"
ok "the gateway is alive; /health: auth, market-data and ingestion up, the ledger down (not built yet)"

# 7. a user registers, signs in and is checked by the gateway
# a sign-in can meet the per-address limit if this check ran a moment ago: retry with a deadline
login() { # EMAIL PASSWORD -> headers in $hdr, body in $body
  end=$(( $(date +%s) + 90 ))
  while :; do
    curl -s -D "$hdr" -o "$body" -X POST -H "$json" -d "{\"email\":\"$1\",\"password\":\"$2\"}" "$GW/api/auth/login"
    [ "$(status_of "$hdr")" != 429 ] && return 0
    [ "$(date +%s)" -lt "$end" ] || fail "sign-in stays rate limited"
    sleep 5
  done
}
tmp=$(mktemp -d); hdr="$tmp/h"; body="$tmp/b"; trap 'rm -rf "$tmp"' EXIT
user="check-$(date +%s)@example.test"
password="pw-$(od -An -N8 -tx1 /dev/urandom | tr -d ' \n')"
[ "$(code POST "$GW/api/auth/register" -H "$json" -d "{\"email\":\"$user\",\"password\":\"$password\"}")" = 201 ] || fail "register did not give 201"
[ "$(code POST "$GW/api/auth/register" -H "$json" -d "{\"email\":\"$user\",\"password\":\"$password\"}")" = 409 ] || fail "registering the same email again did not give 409"
ok "register gives 201, the same email again 409"
login "$user" "$password"
[ "$(status_of "$hdr")" = 200 ] || fail "sign-in did not give 200"
token=$(json_field accessToken < "$body"); user_id=$(json_field userId < "$body")
cookie=$(sed -n 's/^[Ss]et-[Cc]ookie: pp_refresh=\([^;]*\);.*/\1/p' "$hdr" | tr -d '\r')
[ -n "$token" ] && [ -n "$user_id" ] && [ -n "$cookie" ] || fail "sign-in gave no token, user id or refresh cookie"
ok "sign-in gives an access token and a refresh cookie"
curl -fsS -H "Authorization: Bearer $token" "$GW/api/auth/me" | grep -q "\"email\":\"$user\"" || fail "/api/auth/me with the token does not show $user"
[ "$(code GET "$GW/api/auth/me")" = 401 ] || fail "/api/auth/me without a token is not 401"
[ "$(code GET "$GW/api/auth/me" -H 'Authorization: Bearer not.a.token')" = 401 ] || fail "/api/auth/me with a bad token is not 401"
ok "the gateway lets a valid token reach /me, and refuses none or a bad one with 401"

# 8. permissions: a trader cannot control the replay, the seeded admin can, and the ledger is not there
[ "$(code GET "$GW/api/admin/replay/status" -H "Authorization: Bearer $token")" = 403 ] || fail "a trader token on /api/admin/replay/status is not 403"
[ "$(code GET "$GW/api/admin/replay/status")" = 401 ] || fail "/api/admin/replay/status without a token is not 401"
login "$ADMIN_EMAIL" "$ADMIN_PASSWORD"
[ "$(status_of "$hdr")" = 200 ] || fail "the seeded admin cannot sign in with ADMIN_EMAIL and ADMIN_PASSWORD of compose/.env (after you cleared them, the old admin stays in the database: run make -C deploy nuke, or reset the admin's password)"
admin_token=$(json_field accessToken < "$body")
[ -n "$admin_token" ] || fail "the seeded admin's sign-in gave no access token"
status_body=$(curl -s -H "Authorization: Bearer $admin_token" "$GW/api/admin/replay/status")
printf '%s' "$status_body" | grep -q '"state"' || fail "the admin's replay status is not the ingestion service's: $status_body"
ok "replay control: trader 403, no token 401, seeded admin 200 with the real replay status"
[ "$(code GET "$GW/api/ledger/account" -H "Authorization: Bearer $token")" = 502 ] || fail "/api/ledger/account with a token should be 502 (no ledger yet)"
[ "$(code GET "$GW/api/ledger/account")" = 401 ] || fail "/api/ledger/account without a token is not 401"
ok "the ledger routes are checked first (401) and only then fail as 502, since the ledger is not built"

# 9. the stream ticket: stored in Valkey for the user, 30 seconds at most, and taken once
ticket_body=$(curl -s -X POST -H "Authorization: Bearer $token" "$GW/api/auth/stream-ticket")
ticket=$(printf '%s' "$ticket_body" | json_field ticket)
printf '%s' "$ticket" | grep -Eq '^tk_[A-Za-z0-9]{32}$' || fail "no ticket of the contract's form came back (status $(code POST "$GW/api/auth/stream-ticket" -H "Authorization: Bearer $token"))"
stored=$(compose exec -T valkey valkey-cli GET "stream-ticket:$ticket" | tr -d '\r')
[ "$stored" = "$user_id" ] || fail "the ticket in Valkey is not bound to the user ($stored, expected $user_id)"
ttl=$(compose exec -T valkey valkey-cli TTL "stream-ticket:$ticket" | tr -d '\r')
[ "$ttl" -gt 0 ] && [ "$ttl" -le 30 ] || fail "the ticket's TTL is $ttl, expected 1 to 30"
taken=$(compose exec -T valkey valkey-cli GETDEL "stream-ticket:$ticket" | tr -d '\r')
again=$(compose exec -T valkey valkey-cli GETDEL "stream-ticket:$ticket" | tr -d '\r')
[ "$taken" = "$user_id" ] && [ -z "$again" ] || fail "GETDEL did not work once (first: $taken, second: $again)"
ok "stream ticket: 201, stored for the user with a TTL of $ttl s, GETDEL takes it once"

# 10. refresh rotates the cookie and the old one is refused
curl -s -D "$hdr" -o "$body" -X POST -H "Cookie: pp_refresh=$cookie" "$GW/api/auth/refresh"
[ "$(status_of "$hdr")" = 200 ] || fail "refresh with the cookie did not give 200"
cookie2=$(sed -n 's/^[Ss]et-[Cc]ookie: pp_refresh=\([^;]*\);.*/\1/p' "$hdr" | tr -d '\r')
[ -n "$cookie2" ] && [ "$cookie2" != "$cookie" ] || fail "refresh did not rotate the cookie"
[ "$(code POST "$GW/api/auth/refresh" -H "Cookie: pp_refresh=$cookie")" = 401 ] || fail "the old refresh cookie still works"
[ "$(code POST "$GW/api/auth/refresh" -H "Cookie: pp_refresh=$cookie2")" = 401 ] || fail "after a reuse the whole family should be revoked"
ok "refresh rotates the cookie, the old one is refused, and its reuse ends the session"

# 11. who may say which client a request came from: only the edge network (the auth service's trust boundary)
auth_container=$(compose ps -q auth)
nets=$(docker inspect -f '{{range $k, $v := .NetworkSettings.Networks}}{{$k}} {{end}}' "$auth_container")
edge_net=$(printf '%s\n' $nets | grep 'edge$' | head -n 1); default_net=$(printf '%s\n' $nets | grep 'default$' | head -n 1)
[ -n "$edge_net" ] && [ -n "$default_net" ] || fail "auth is not on both the edge and the default network ($nets)"
probe() { # NETWORK HOST: 12 sign-in attempts of 12 different "clients" (X-Forwarded-For) from a helper container on that network
  docker run --rm --network "$1" postgres:17.2-alpine sh -c '
    i=1; while [ $i -le 12 ]; do
      wget -S -O /dev/null --header "Content-Type: application/json" --header "X-Forwarded-For: 203.0.113.$i" \
        --post-data "{\"email\":\"probe$i@example.test\",\"password\":\"not-a-password-$i\"}" "http://'"$2"':8080/login" 2>&1 | sed -n "s/.*HTTP\/1.1 \([0-9]*\).*/\1/p" | head -n 1
      i=$((i + 1))
    done' | tr '\n' ' '
}
sleep 61 # a fresh minute for the per-address windows
twelve_401="401 401 401 401 401 401 401 401 401 401 401 401 "
edge_codes=$(probe "$edge_net" auth-edge)
[ "$edge_codes" = "$twelve_401" ] || fail "from the edge network the forwarded addresses were not believed (twelve different clients should each get a 401): $edge_codes"
default_codes=$(probe "$default_net" auth)
[ "$default_codes" = "401 401 401 401 401 401 401 401 401 401 429 429 " ] || fail "a peer outside the edge network should be one client: ten 401 then 429, got: $default_codes"
ok "edge peers are believed (12 different clients, all 401), a default-network peer cannot choose its client address (ten 401 then 429)"

# 11b. through the gateway the same holds: a spoofed X-Forwarded-For does not make a new client (the gateway writes the header itself)
gw_codes=""
i=1
while [ $i -le 12 ]; do
  gw_codes="$gw_codes$(code POST "$GW/api/auth/login" -H "$json" -H "X-Forwarded-For: 198.51.100.$i" -d "{\"email\":\"gwprobe$i@example.test\",\"password\":\"not-a-password-$i\"}") "
  i=$((i + 1))
done
case "$gw_codes" in *429*) ok "through the gateway a spoofed X-Forwarded-For does not give a fresh rate-limit bucket (429 within 12 attempts)";; *) fail "twelve sign-ins with different X-Forwarded-For through the gateway were never limited: $gw_codes";; esac

# 12. auth is not published on a host port
published=$(docker inspect --format '{{json .NetworkSettings.Ports}}' "$auth_container" | grep -c '"HostPort"' || true)
[ "$published" = 0 ] || fail "auth publishes a host port"
ok "auth publishes no host port"
