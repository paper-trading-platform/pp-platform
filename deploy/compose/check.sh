#!/bin/sh
# Acceptance check for the running dev stack (E0.4): one OK line per check, stops at the first failure.
#
# This file is only the checklist. Details live next to what they check:
#   init/kafka-topics.sh verify     topics, partitions, retention, cleanup policy (reads contracts/events/topics.yaml)
#   init/seaweedfs-bucket.sh verify bucket
#   checks/timescale.sql            databases and reader role
set -eu

here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)

compose() {
  docker compose --env-file "$here/.env" -f "$here/docker-compose.yml" -f "$here/docker-compose.local.yml" "$@"
}

ok() { printf 'OK   %s\n' "$*"; }
fail() { printf 'FAIL %s\n' "$*" >&2; exit 1; }

# One line per container: service|state|health|exit code
stack=$(compose ps --all --format '{{.Service}}|{{.State}}|{{.Health}}|{{.ExitCode}}') ||
  fail "docker compose ps failed (is Docker running and compose/.env present?)"

found() { printf '%s\n' "$stack" | grep "^$1|" || echo "$1: no container"; }

assert_healthy() {
  printf '%s\n' "$stack" | grep -qx "$1|running|healthy|0" ||
    fail "$1 is not running and healthy (found: $(found "$1"))"
  ok "$1 is healthy"
}

assert_job_succeeded() {
  printf '%s\n' "$stack" | grep -qx "$1|exited||0" ||
    fail "$1 did not exit with code 0 (found: $(found "$1"))"
  ok "$1 completed"
}

# Runs a one-shot container whose script prints its own OK lines and its own FAIL reason.
run_job() {
  compose run --rm --no-deps -T "$@" || fail "$* failed"
}

for service in kafka pg-auth pg-ledger timescale valkey seaweedfs; do
  assert_healthy "$service"
done

assert_job_succeeded kafka-init
assert_job_succeeded seaweedfs-init

run_job kafka-init verify
run_job seaweedfs-init verify

compose exec -T timescale psql --username=postgres --dbname=postgres \
  --quiet --set=ON_ERROR_STOP=1 <"$here/checks/timescale.sql" || fail "TimescaleDB check failed (reason printed above)"
ok "TimescaleDB databases and reader role exist"
