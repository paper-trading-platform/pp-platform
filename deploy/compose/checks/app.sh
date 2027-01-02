#!/bin/sh
# Acceptance check for the application profile (E0.15, E0.19, E0.21 to E0.24), run by `make -C deploy test-app` after `make -C deploy up-app`.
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
STREAM_PORT=$(get STREAM_PORT); STREAM_PORT=${STREAM_PORT:-8090}
ADMIN_EMAIL=$(get ADMIN_EMAIL)
ADMIN_PASSWORD=$(get ADMIN_PASSWORD)
DEADLINE=${APP_CHECK_DEADLINE:-60}
GW="http://localhost:$GW_PORT"
STREAM="http://localhost:$STREAM_PORT"
DASH_ORIGIN="http://localhost:$DASH_PORT"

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
for svc in tick-writer-migrate market-data-api-migrate auth-migrate ledger-migrate; do
  printf '%s\n' "$states" | grep -qx "$svc|exited||0" || fail "$svc did not complete (found: $(printf '%s\n' "$states" | grep "^$svc|" || echo none))"
  ok "$svc completed"
done
for svc in tick-writer market-data-api ingestion auth ledger gateway stream-gateway dashboard; do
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
# the replay state from ingestion's ops endpoint (open by design, E2.6); the control API needs an admin token since E2.7.
# A state that cannot be read fails the check: a silently skipped "finished, so every row is stored" proves nothing.
health=$(compose exec -T ingestion wget -qO- http://127.0.0.1:9101/healthz 2>/dev/null | tr -d '\r') || fail "cannot read ingestion's /healthz on :9101"
case "$health" in
  *'"replay":{"state":"'*) ;;
  *) fail "ingestion's /healthz has no replay state: $health" ;;
esac
case "$health" in
  *'"state":"stopped"'*) [ "$rows" -eq "$total" ] || fail "the replay finished but the table has $rows of $total ticks" ;;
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

# 6. the gateway is alive, and so is every backend
[ "$(code GET "$GW/healthz")" = 200 ] || fail "the gateway's /healthz is not 200"
health=$(curl -s "$GW/health")
[ "$(code GET "$GW/health")" = 200 ] || fail "the gateway's /health is not 200: $health"
for name in auth market-data ledger ingestion; do
  printf '%s' "$health" | grep -q "\"$name\":\"up\"" || fail "/health does not say $name is up: $health"
done
ok "the gateway is alive; /health is 200: auth, market-data, the ledger and ingestion up"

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

# 8. permissions: a trader cannot control the replay, the seeded admin can, and the ledger asks for a token
[ "$(code GET "$GW/api/admin/replay/status" -H "Authorization: Bearer $token")" = 403 ] || fail "a trader token on /api/admin/replay/status is not 403"
[ "$(code GET "$GW/api/admin/replay/status")" = 401 ] || fail "/api/admin/replay/status without a token is not 401"
login "$ADMIN_EMAIL" "$ADMIN_PASSWORD"
[ "$(status_of "$hdr")" = 200 ] || fail "the seeded admin cannot sign in with ADMIN_EMAIL and ADMIN_PASSWORD of compose/.env (after you cleared them, the old admin stays in the database: run make -C deploy nuke, or reset the admin's password)"
admin_token=$(json_field accessToken < "$body")
[ -n "$admin_token" ] || fail "the seeded admin's sign-in gave no access token"
status_body=$(curl -s -H "Authorization: Bearer $admin_token" "$GW/api/admin/replay/status")
printf '%s' "$status_body" | grep -q '"state"' || fail "the admin's replay status is not the ingestion service's: $status_body"
ok "replay control: trader 403, no token 401, seeded admin 200 with the real replay status"
ledger_code=$(code GET "$GW/api/ledger/account" -H "Authorization: Bearer $token")
[ "$ledger_code" = 200 ] || fail "/api/ledger/account with a token is not 200 (got $ledger_code)"
[ "$(code GET "$GW/api/ledger/account")" = 401 ] || fail "/api/ledger/account without a token is not 401"
ok "the ledger answers through the gateway: 200 with a token, 401 without"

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

# ---- the stream gateway (E0.21): real streams with real tickets; the script prints outcomes, never a ticket or a token ----
sgw_user="stream-$(date +%s)@example.test"   # a user of its own: the ticket limit is per user (10 a minute)
[ "$(code POST "$GW/api/auth/register" -H "$json" -d "{\"email\":\"$sgw_user\",\"password\":\"$password\"}")" = 201 ] || fail "register of the stream check user did not give 201"
login "$sgw_user" "$password"
[ "$(status_of "$hdr")" = 200 ] || fail "the stream check user cannot sign in"
stoken=$(json_field accessToken < "$body")
[ -n "$stoken" ] || fail "the stream check user got no access token"
new_ticket() { # prints a fresh ticket of the user
  t=$(curl -s -X POST -H "Authorization: Bearer $stoken" "$GW/api/auth/stream-ticket" | json_field ticket)
  printf '%s' "$t" | grep -Eq '^tk_[A-Za-z0-9]{32}$' || fail "no stream ticket for the stream check user"
  printf '%s' "$t"
}
# stream_code TICKET QUERY_EXTRA ORIGIN -> the HTTP status of GET /stream (an open stream is cut after 3 s, which curl reports as the status it already got)
stream_code() {
  if [ -n "${3-}" ]; then
    curl -s -o /dev/null -w '%{http_code}' --max-time 3 -H "Origin: $3" "$STREAM/stream?ticket=$1$2" || true
  else
    curl -s -o /dev/null -w '%{http_code}' --max-time 3 "$STREAM/stream?ticket=$1$2" || true
  fi
}
three="BTCUSDT,ETHUSDT,SOLUSDT"
[ "$(code GET "$STREAM/healthz")" = 200 ] || fail "the stream gateway's /healthz is not 200"
# the price feed starts at the end of the topic and needs live ticks: make sure the replay is running (start is allowed from idle and stopped)
replay_state() { curl -s -H "Authorization: Bearer $admin_token" "$GW/api/admin/replay/status" | json_field state; }
case "$(replay_state)" in
  idle|stopped)
    [ "$(code POST "$GW/api/admin/replay/start" -H "Authorization: Bearer $admin_token" -H "$json" -d "{\"datasetId\":\"$DATASET\",\"speed\":100}")" = 200 ] || fail "could not start the replay again (it had finished)"
    ok "the replay had finished: started it again, as the admin, so prices flow" ;;
  paused)
    [ "$(code POST "$GW/api/admin/replay/resume" -H "Authorization: Bearer $admin_token")" = 200 ] || fail "could not resume the paused replay"
    ok "the replay was paused: resumed it" ;;
esac
wait_for "the stream gateway's /readyz is not 200 (no prices from Kafka)" sh -c "[ \"\$(curl -s -o /dev/null -w '%{http_code}' '$STREAM/readyz')\" = 200 ]"
ok "the stream gateway is healthy and its /readyz is 200 (the feed has seen no outage; the price event below proves ticks arrive)"

# the origin is checked before the ticket is touched: a wrong or missing Origin is a 403 and the same ticket still works
t1=$(new_ticket)
[ "$(stream_code "$t1" "&symbols=$three" "http://evil.example")" = 403 ] || fail "a wrong Origin on /stream is not 403"
[ "$(stream_code "$t1" "&symbols=$three" "")" = 403 ] || fail "no Origin on /stream is not 403"
[ "$(stream_code "$t1" "&symbols=$three" "$DASH_ORIGIN/")" = 403 ] || fail "an Origin with a trailing slash is not 403"
ok "a wrong, a missing and a look-alike Origin are 403 on /stream"

# a real stream with that same ticket: 200 text/event-stream, ': connected', then real price events
raw="$tmp/stream"
curl -sN -D "$tmp/sh" --max-time "$DEADLINE" -H "Origin: $DASH_ORIGIN" "$STREAM/stream?ticket=$t1&symbols=$three" -o "$raw" 2>/dev/null &
first_curl=$!
holders="$first_curl"
trap 'kill $holders 2>/dev/null || true; rm -rf "$tmp"' EXIT
wait_for "no price event on the first stream" grep -q '^event: price' "$raw"
kill "$first_curl" 2>/dev/null || true; wait "$first_curl" 2>/dev/null || true; holders=""   # closed now: it must not hold one of the user's 3 slots
[ "$(status_of "$tmp/sh")" = 200 ] || fail "/stream with a good ticket and the right Origin is not 200 (the ticket should have survived the 403s)"
grep -qi '^content-type: text/event-stream' "$tmp/sh" || fail "/stream does not answer text/event-stream"
# lowercased first: Git for Windows' grep 3.0 crashes on -i together with -F
tr -d '\r' < "$tmp/sh" | tr 'A-Z' 'a-z' | grep -qxF "access-control-allow-origin: $DASH_ORIGIN" || fail "the allowed origin is not echoed in Access-Control-Allow-Origin"
[ "$(head -n 1 "$raw" | tr -d '\r')" = ': connected' ] || fail "the stream does not start with ': connected' (got: $(head -n 1 "$raw" | cut -c1-60))"
data=$(grep -m1 -A1 '^event: price' "$raw" | sed -n 's/^data: //p' | tr -d '\r' | head -n 1)
printf '%s' "$data" | grep -Eq '^\{"symbol":"(BTCUSDT|ETHUSDT|SOLUSDT)","price":"[0-9]+\.[0-9]{8}","tsUs":[0-9]+,"seq":[0-9]+\}$' || fail "no real price event within ${DEADLINE}s (got: $data)"
ok "the 403s did not use the ticket; /stream gives 200 text/event-stream, starts with ': connected' and sends a real price event: $data"

# the ticket works once
[ "$(stream_code "$t1" "&symbols=$three" "$DASH_ORIGIN")" = 401 ] || fail "the same ticket a second time is not 401"
curl -s --max-time 3 -H "Origin: $DASH_ORIGIN" "$STREAM/stream?ticket=$t1&symbols=$three" | grep -q 'ticket-invalid' || fail "the second use of a ticket is not the problem type ticket-invalid"
ok "the same ticket the second time is 401 ticket-invalid"

# limits: 21 symbols is a 400 before the ticket is taken (the ticket survives); no ticket and a token in the URL is a 401
t2=$(new_ticket)
syms21=$(i=1; while [ $i -le 21 ]; do printf 'SYM%02d,' $i; i=$((i + 1)); done); syms21=${syms21%,}
[ "$(stream_code "$t2" "&symbols=$syms21" "$DASH_ORIGIN")" = 400 ] || fail "21 symbols is not 400"
curl -s --max-time 3 -H "Origin: $DASH_ORIGIN" "$STREAM/stream?ticket=$t2&symbols=$syms21" | grep -q 'too-many-symbols' || fail "21 symbols is not the problem type too-many-symbols"
[ "$(stream_code "$t2" "&symbols=$three" "$DASH_ORIGIN")" = 200 ] || fail "the ticket was used up by the refused 21-symbol request"
[ "$(curl -s -o /dev/null -w '%{http_code}' --max-time 3 -H "Origin: $DASH_ORIGIN" "$STREAM/stream?access_token=$stoken&symbols=$three")" = 401 ] || fail "an access token in the URL is not refused with 401"
ok "21 symbols is 400 and keeps the ticket; an access token in the URL does not authenticate (401)"

# at most 3 open connections per user: hold three open, the 4th is 429 with Retry-After, and a freed slot works again
for n in 1 2 3; do
  tn=$(new_ticket)
  curl -sN --max-time 120 -D "$tmp/hold$n" -H "Origin: $DASH_ORIGIN" "$STREAM/stream?ticket=$tn&symbols=$three" -o /dev/null 2>/dev/null &
  holders="$holders $!"
done
wait_for "three streams are not open" sh -c "for n in 1 2 3; do grep -q '^HTTP/[0-9.]* 200' '$tmp/hold'\$n || exit 1; done"
t4=$(new_ticket)
curl -s -D "$tmp/h4" -o "$tmp/b4" --max-time 3 -H "Origin: $DASH_ORIGIN" "$STREAM/stream?ticket=$t4&symbols=$three" || true
[ "$(status_of "$tmp/h4")" = 429 ] || fail "the 4th open connection of a user is not 429 (got $(status_of "$tmp/h4"))"
grep -qi '^retry-after: ' "$tmp/h4" || fail "the 429 has no Retry-After header"
grep -q 'too-many-connections' "$tmp/b4" || fail "the 4th connection is not the problem type too-many-connections"
set -- $holders; kill "$1" 2>/dev/null || true; wait "$1" 2>/dev/null || true
# the server frees the slot when it sees the closed connection (at once in practice); at most 3 tries keep the tickets under 10 a minute (7 used so far)
tries=0; slot=""
while [ "$tries" -lt 3 ]; do
  tries=$((tries + 1))
  t5=$(new_ticket)
  [ "$(stream_code "$t5" "&symbols=$three" "$DASH_ORIGIN")" = 200 ] && { slot=yes; break; }
  sleep 2
done
[ -n "$slot" ] || fail "a slot did not come back after a connection was closed (3 tries)"
kill $holders 2>/dev/null || true
ok "3 open connections are allowed, the 4th is 429 with Retry-After, and a closed one frees a slot"

# the stream gateway publishes only 127.0.0.1
sg=$(compose ps -q stream-gateway)
bound=$(docker inspect --format '{{range $p, $b := .NetworkSettings.Ports}}{{range $b}}{{.HostIp}} {{end}}{{end}}' "$sg" | tr -s ' ')
[ "$bound" = "127.0.0.1 " ] || fail "the stream gateway publishes on: '$bound' (only 127.0.0.1 is allowed)"
ok "the stream gateway publishes only 127.0.0.1"

# ---- the ledger (E0.24): one real order through the gateway, and its event on the user's stream ----
LEDGER_DB=$(get LEDGER_DB_NAME); LEDGER_DB=${LEDGER_DB:-ledger}
psql_ledger() { compose exec -T pg-ledger psql -U postgres -d "$LEDGER_DB" -tA -c "$1" | tr -d '\r'; }
psql_market() { compose exec -T timescale psql -U postgres -d marketdata -tA -c "$1" | tr -d '\r'; }
# micro AMOUNT: a cash string with 6 decimals as an integer of micro-USD (money is never a float)
micro() {
  printf '%s' "$1" | grep -Eq '^[0-9]+\.[0-9]{6}$' || fail "not a cash amount with 6 decimals: '$1'"
  printf '%s' "$1" | tr -d . | sed 's/^0*\([0-9]\)/\1/'
}
# JSON without the spaces a service may put after a colon or comma (the values compared here have none)
compact() { tr -d ' \r\n'; }
disabled_sym=""   # an instrument this script disabled and has not enabled again yet
set_status() { # SYMBOL disable|enable, as the admin: the HTTP status, the body in $tmp/inst
  curl -s -o "$tmp/inst" -w '%{http_code}' -X POST -H "Authorization: Bearer $admin_token" "$GW/api/admin/instruments/$1/$2"
}
cleanup() {
  if [ -n "$disabled_sym" ]; then
    [ "$(set_status "$disabled_sym" enable)" = 200 ] || { sleep 2; [ "$(set_status "$disabled_sym" enable)" = 200 ]; } || echo "WARNING: $disabled_sym is still disabled: enable it through POST /api/admin/instruments/$disabled_sym/enable" >&2
  fi
  kill $holders 2>/dev/null || true
  wait $holders 2>/dev/null || true   # Windows cannot remove a file a process still has open
  rm -rf "$tmp"
}
trap cleanup EXIT
trap 'exit 130' INT; trap 'exit 143' TERM   # dash does not run the EXIT trap on a signal by itself

lg_user="ledger-$(date +%s)@example.test"
[ "$(code POST "$GW/api/auth/register" -H "$json" -d "{\"email\":\"$lg_user\",\"password\":\"$password\"}")" = 201 ] || fail "register of the ledger check user did not give 201"
login "$lg_user" "$password"
[ "$(status_of "$hdr")" = 200 ] || fail "the ledger check user cannot sign in"
ltoken=$(json_field accessToken < "$body"); lg_id=$(json_field userId < "$body")
[ -n "$ltoken" ] && [ -n "$lg_id" ] || fail "the ledger check user got no access token or user id"
account_cash() { curl -s -H "Authorization: Bearer $ltoken" "$GW/api/ledger/account" | compact | json_field cash; }
cash_before=$(account_cash)
[ "$cash_before" = 100000.000000 ] || fail "a new account does not start with 100000.000000 (got '$cash_before')"
ok "a new user's account starts with 100000.000000"

# the stream is open before the order: order events are read from the end of the topic, so a later stream would never see this one
lticket=$(curl -s -X POST -H "Authorization: Bearer $ltoken" "$GW/api/auth/stream-ticket" | json_field ticket)
[ -n "$lticket" ] || fail "no stream ticket for the ledger check user"
curl -sN --max-time 120 -H "Origin: $DASH_ORIGIN" "$STREAM/stream?ticket=$lticket&symbols=$first" -o "$tmp/orders" 2>/dev/null &
holders="$holders $!"
wait_for "the ledger check user's stream did not open" grep -q '^: connected' "$tmp/orders"

qty=0.00100000
order="{\"type\":\"market\",\"symbol\":\"$first\",\"side\":\"buy\",\"quantity\":\"$qty\"}"
order_key="check-$(od -An -N16 -tx1 /dev/urandom | tr -d ' \n')"
place() { # headers in $tmp/oh, body in $tmp/ob
  curl -s -D "$tmp/oh" -X POST -H "$json" -H "Authorization: Bearer $ltoken" -H "Idempotency-Key: $order_key" -d "$order" "$GW/api/ledger/orders" | compact > "$tmp/ob"
}
# the order's own id: the fill inside the order has one too, so the fill is cut out first
order_id_of() { sed 's/"fill":{[^}]*}//' "$1" | json_field id; }
place
[ "$(status_of "$tmp/oh")" = 201 ] || fail "a market buy of $qty $first is not 201: $(status_of "$tmp/oh") $(cat "$tmp/ob")"
order_id=$(order_id_of "$tmp/ob"); notional=$(json_field notional < "$tmp/ob")
[ -n "$order_id" ] && grep -q '"status":"filled"' "$tmp/ob" && [ -n "$notional" ] || fail "the market buy is not a filled order with a fill: $(cat "$tmp/ob")"
ok "a market buy of $qty $first through the gateway is 201 and filled (notional $notional)"
place
[ "$(status_of "$tmp/oh")" = 200 ] || fail "the same key and body again is not 200 (got $(status_of "$tmp/oh"))"
tr -d '\r' < "$tmp/oh" | grep -qix 'idempotent-replayed: true' || fail "the repeated order is not marked Idempotent-Replayed: true"
[ "$(order_id_of "$tmp/ob")" = "$order_id" ] || fail "the repeated order has another id"
ok "the same key again replays the same order (200, Idempotent-Replayed)"

cash_after=$(account_cash)
paid=$(( $(micro "$cash_before") - $(micro "$cash_after") ))
[ "$paid" = "$(micro "$notional")" ] || fail "cash went from $cash_before to $cash_after, which is not the fill's notional $notional"
positions=$(curl -s -H "Authorization: Bearer $ltoken" "$GW/api/ledger/positions" | compact)
[ "$(printf '%s' "$positions" | grep -o '"symbol":"' | wc -l)" -eq 1 ] && printf '%s' "$positions" | grep -q "\"symbol\":\"$first\",\"quantity\":\"$qty\"" || fail "the positions are not exactly $qty $first: $positions"
ok "after both requests cash fell by exactly one notional and the position is $qty $first"
[ "$(code GET "$GW/api/ledger/orders/$order_id" -H "Authorization: Bearer $ltoken")" = 200 ] || fail "the owner cannot read the order"
[ "$(code GET "$GW/api/ledger/orders/$order_id" -H "Authorization: Bearer $stoken")" = 404 ] || fail "another user's read of the order is not 404"
ok "the owner reads the order, another user gets 404"

wait_for "no order event for the order on the user's stream (the outbox relay, Kafka or the stream gateway)" sh -c "grep -A3 '^event: order' '$tmp/orders' | tr -d ' ' | grep -q '\"orderId\":\"$order_id\"'"
wait_for "the order's outbox row is not marked published" sh -c "[ \"\$(docker compose --env-file '$env_file' -f '$here/docker-compose.yml' -f '$here/docker-compose.local.yml' -f '$here/docker-compose.app.yml' exec -T pg-ledger psql -U postgres -d '$LEDGER_DB' -tA -c \"SELECT count(*) FROM outbox WHERE key = '$lg_id' AND published_at IS NOT NULL\" | tr -d '\\r')\" -ge 1 ]"
outbox=$(psql_ledger "SELECT count(*) || ' ' || count(published_at) FROM outbox WHERE key = '$lg_id'")
[ "$outbox" = "1 1" ] || fail "the account should have one outbox row, published (found rows and published: $outbox)"
ok "the order's event reached the user's stream; one outbox row, published"

lg=$(compose ps -q ledger)
[ -n "$lg" ] || fail "no ledger container"
ports=$(docker inspect --format '{{json .NetworkSettings.Ports}}' "$lg") && [ -n "$ports" ] || fail "cannot read the ledger container's ports"
case "$ports" in *'"HostPort"'*) fail "the ledger publishes a host port";; esac
ok "the ledger publishes no host port"

# market-data-api announces a status change (E17.4). It disables a symbol other than the one bought (the ledger caches instruments for 60 s)
# and enables it again; `cleanup` does that too if a check fails in between.
inst=""
for sym in $symbols; do
  [ "$sym" != "$first" ] || continue
  if curl -s "$GW/api/market/instruments/$sym" | grep -q '"status":"active"'; then inst=$sym; break; fi
done
[ -n "$inst" ] || fail "no active demo symbol besides $first to disable"
[ "$(code POST "$GW/api/admin/instruments/$inst/disable" -H "Authorization: Bearer $ltoken")" = 403 ] || fail "a trader can disable an instrument (not 403)"
version_before=$(psql_market "SELECT status_version FROM instruments WHERE symbol = '$inst'")
printf '%s' "$version_before" | grep -Eq '^[0-9]+$' || fail "cannot read the status version of $inst (got '$version_before')"
# a fresh admin token: the first one is minutes old by now, and the enable below must not meet an expired one (15 minutes)
login "$ADMIN_EMAIL" "$ADMIN_PASSWORD"
admin_token=$(json_field accessToken < "$body")
[ "$(status_of "$hdr")" = 200 ] && [ -n "$admin_token" ] || fail "the admin cannot sign in again"
status_published() { # VERSION: the relay has announced that version of $inst
  wait_for "the relay did not publish version $1 of $inst's status" sh -c "[ \"\$(docker compose --env-file '$env_file' -f '$here/docker-compose.yml' -f '$here/docker-compose.local.yml' -f '$here/docker-compose.app.yml' exec -T timescale psql -U postgres -d marketdata -tA -c \"SELECT status_published_version FROM instruments WHERE symbol = '$inst'\" | tr -d '\\r')\" = $1 ]"
}
disabled_sym=$inst
[ "$(set_status "$inst" disable)" = 200 ] && grep -q '"status":"disabled"' "$tmp/inst" || fail "the admin cannot disable $inst: $(cat "$tmp/inst")"
version=$((version_before + 1))
status_published "$version"
# `sh -c` keeps Git Bash from rewriting the container's path
events=$(compose exec -T kafka sh -c '/opt/kafka/bin/kafka-console-consumer.sh --bootstrap-server localhost:9092 --topic instrument-status --from-beginning --timeout-ms 8000 2>/dev/null' || true)
printf '%s\n' "$events" | tr -d ' \r' | grep "\"symbol\":\"$inst\"" | grep '"status":"disabled"' | grep -Eq "\"statusVersion\":$version[,}]" || fail "instrument-status has no event for $inst, disabled, version $version"
[ "$(set_status "$inst" enable)" = 200 ] && grep -q '"status":"active"' "$tmp/inst" || fail "the admin cannot enable $inst again: $(cat "$tmp/inst")"
disabled_sym=""
status_published $((version + 1))   # the compacted topic must not be left saying "disabled"
ok "a trader cannot disable $inst (403); the admin can, instrument-status carries the event, and $inst is active again"

# ---- the dashboard through the gateway, and the watchlists (E0.22; E11.10 and E4.5) ----
DASH="http://localhost:$DASH_PORT"
cfg=$(curl -fsS "$DASH/config.json") || fail "the dashboard does not serve /config.json"
[ "$cfg" = "{\"streamBaseUrl\":\"http://localhost:$STREAM_PORT\"}" ] || fail "/config.json does not name the stream gateway at STREAM_PORT: $cfg"
curl -sI "$DASH/config.json" | tr -d '\r' | grep -qi '^cache-control: no-store' || fail "/config.json is cacheable"
ok "the dashboard serves /config.json with the stream URL of STREAM_PORT, not cacheable"
curl -fsS "$DASH/api/market/instruments?q=$first" | grep -q "\"symbol\":\"$first\"" || fail "/api/market/instruments through the dashboard does not reach the API"
[ "$(code GET "$DASH/api/auth/me")" = 401 ] || fail "/api/auth/me through the dashboard without a token is not 401 (the gateway's answer)"
[ "$(code GET "$DASH/api/market/watchlists")" = 401 ] || fail "/api/market/watchlists through the dashboard without a token is not 401"
ok "the dashboard's /api/ is the gateway: market reads work, protected routes say 401"

# watchlists through the gateway: the service checks the token itself and keeps each user's lists apart
wl_a="check-wl-a-$(date +%s)@example.test"; wl_b="check-wl-b-$(date +%s)@example.test"
wl_user() { # EMAIL -> access token
  [ "$(code POST "$GW/api/auth/register" -H "$json" -d "{\"email\":\"$1\",\"password\":\"$password\"}")" = 201 ] || fail "register of $1 did not give 201"
  login "$1" "$password"
  [ "$(status_of "$hdr")" = 200 ] || fail "sign-in of $1 did not give 200"
  json_field accessToken < "$body"
}
tok_a=$(wl_user "$wl_a"); tok_b=$(wl_user "$wl_b")
[ -n "$tok_a" ] && [ -n "$tok_b" ] || fail "no tokens for the watchlist users"
created=$(curl -s -i -X POST -H "$json" -H "Authorization: Bearer $tok_a" -d "{\"name\":\"Check\",\"symbols\":[\"$first\"]}" "$GW/api/market/watchlists")
printf '%s' "$created" | head -n 1 | grep -q ' 201' || fail "creating a watchlist did not give 201: $(printf '%s' "$created" | head -n 1)"
wl_id=$(printf '%s' "$created" | tr -d '\r' | sed -n 's/.*"id":"\([^"]*\)".*/\1/p' | head -n 1)
printf '%s' "$created" | tr -d '\r' | grep -qi "^location: /api/market/watchlists/$wl_id\$" || fail "the Location header of the new watchlist is wrong"
[ "$(code GET "$GW/api/market/watchlists/$wl_id" -H "Authorization: Bearer $tok_a")" = 200 ] || fail "the owner cannot read the watchlist"
[ "$(code GET "$GW/api/market/watchlists/$wl_id" -H "Authorization: Bearer $tok_b")" = 404 ] || fail "another user can see the watchlist (not 404)"
[ "$(code DELETE "$GW/api/market/watchlists/$wl_id" -H "Authorization: Bearer $tok_b")" = 404 ] || fail "another user can delete the watchlist (not 404)"
curl -s -H "Authorization: Bearer $tok_b" "$GW/api/market/watchlists" | grep -q '"items":\[\]' || fail "the other user's list of watchlists is not empty"
[ "$(code DELETE "$GW/api/market/watchlists/$wl_id" -H "Authorization: Bearer $tok_a")" = 204 ] || fail "the owner cannot delete the watchlist"
[ "$(code GET "$GW/api/market/watchlists/$wl_id" -H "Authorization: Bearer ${tok_a}x")" = 401 ] || fail "a damaged token is not 401"
ok "watchlists: create (201, Location), the owner reads and deletes, another user gets 404 on read and delete and sees none, a damaged token is 401"

# ---- who the gateway believes about the client (E0.23; E12.5) ----
gw_container=$(compose ps -q gateway)
gw_nets=$(docker inspect -f '{{range $k, $v := .NetworkSettings.Networks}}{{$k}} {{end}}' "$gw_container")
gw_edge=$(printf '%s\n' $gw_nets | grep 'edge$' | head -n 1); gw_default=$(printf '%s\n' $gw_nets | grep 'default$' | head -n 1)
[ -n "$gw_edge" ] && [ -n "$gw_default" ] || fail "the gateway is not on both the edge and the default network ($gw_nets)"
gw_probe() { # NETWORK HOST FIRST_OCTETS: twelve sign-ins through the gateway with twelve different X-Forwarded-For addresses
  docker run --rm --network "$1" postgres:17.2-alpine sh -c '
    i=1; while [ $i -le 12 ]; do
      wget -S -O /dev/null --header "Content-Type: application/json" --header "X-Forwarded-For: '"$3"'.$i" \
        --post-data "{\"email\":\"gwclient$i@example.test\",\"password\":\"not-a-password-$i\"}" "http://'"$2"':8080/api/auth/login" 2>&1 | sed -n "s/.*HTTP\/1.1 \([0-9]*\).*/\1/p" | head -n 1
      i=$((i + 1))
    done' | tr '\n' ' '
}
sleep 61 # a fresh minute for the per-address windows
edge_gw=$(gw_probe "$gw_edge" gateway-edge 192.0.2)
[ "$edge_gw" = "$twelve_401" ] || fail "from the edge network twelve different client addresses should be twelve clients (twelve 401): $edge_gw"
default_gw=$(gw_probe "$gw_default" gateway 198.18.0)
[ "$default_gw" = "401 401 401 401 401 401 401 401 401 401 429 429 " ] || fail "from the default network the gateway must not believe the header: one client, ten 401 then 429, got: $default_gw"
ok "the gateway believes the client address from the edge network (12 clients, all 401) and not from the default network (one client, ten 401 then 429)"
# and from the host, through the published port: the same forged header is not believed either (one client: exactly ten 401 then 429). This
# also pins which network Docker routes the published port through: if it came in over the edge network the host would be trusted.
host_gw=""
i=1
while [ $i -le 12 ]; do
  host_gw="$host_gw$(code POST "$GW/api/auth/login" -H "$json" -H "X-Forwarded-For: 198.19.0.$i" -d "{\"email\":\"hostclient$i@example.test\",\"password\":\"not-a-password-$i\"}") "
  i=$((i + 1))
done
[ "$host_gw" = "401 401 401 401 401 401 401 401 401 401 429 429 " ] || fail "from the host through the published port the forged header must not be believed (one client: ten 401 then 429), got: $host_gw"
ok "from the host through the published port a forged X-Forwarded-For is not believed either (ten 401 then 429)"
