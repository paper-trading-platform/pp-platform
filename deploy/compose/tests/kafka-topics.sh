#!/bin/sh
# Unit checks for deploy/compose/init/kafka-topics.sh (E17.1a). No Docker and no broker: the Kafka
# CLIs are stubs that record their arguments, and --describe answers from files this script writes.
# Run by `make -C deploy test-unit`. The fixtures are in tests/fixtures/.
set -eu

here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
script=$here/../init/kafka-topics.sh
fixtures=$here/fixtures
contract=$here/../../../contracts/events/topics.yaml
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

bin=$work/bin
state=$work/state
log=$work/calls.log
mkdir -p "$bin" "$state"
failures=0

pass() { printf 'OK   %s\n' "$1"; }
fail() { printf 'FAIL %s\n' "$1" >&2; failures=$((failures + 1)); }

cat >"$bin/kafka-topics.sh" <<'STUB'
#!/bin/sh
echo "kafka-topics $*" >>"$KAFKA_STUB_LOG"
topic=
prev=
for arg in "$@"; do
  if [ "$prev" = --topic ]; then topic=$arg; fi
  prev=$arg
done
case " $* " in
  *" --describe "*)
    if [ -f "$KAFKA_STUB_STATE/$topic" ]; then cat "$KAFKA_STUB_STATE/$topic"; exit 0; fi
    echo "Error: topic '$topic' does not exist" >&2
    exit 1
    ;;
esac
exit 0
STUB
cat >"$bin/kafka-configs.sh" <<'STUB'
#!/bin/sh
echo "kafka-configs $*" >>"$KAFKA_STUB_LOG"
exit 0
STUB
chmod +x "$bin/kafka-topics.sh" "$bin/kafka-configs.sh"

# Prints the topic list that list_topics gives for a topics file (sourcing the script without running it).
topic_list() {
  KAFKA_TOPICS_LIB=1 KAFKA_TOPICS_FILE=$1 sh -c '. "$0"; list_topics' "$script"
}

# Runs the real script in one mode against a topics file, with the stubs. Output goes to stdout and stderr.
run_script() {
  : >"$log"
  env KAFKA_BIN="$bin" KAFKA_TOPICS_FILE="$2" KAFKA_STUB_LOG="$log" KAFKA_STUB_STATE="$state" \
    KAFKA_TOPIC_REPLICATION_FACTOR=1 KAFKA_TICKS_RETENTION_MS=14400000 \
    KAFKA_TICKS_RETENTION_BYTES=1073741824 sh "$script" "$1"
}

# Seeds what `kafka-topics --describe` would print for a topic: name, partitions, non-default configs.
describe() {
  printf 'Topic: %s PartitionCount: %s ReplicationFactor: 1 Configs: %s\n' "$1" "$2" "$3" >"$state/$1"
}

# 1. The topic list: cleanup is read per topic, defaults to delete, and a bad value fails.
if out=$(topic_list "$contract" 2>"$work/err"); then
  if printf '%s\n' "$out" | grep -qx 'instrument-status 1 30d compact' &&
    printf '%s\n' "$out" | grep -q '^ticks .* delete$'; then
    pass "list_topics reads cleanup for the real contract (instrument-status compact, ticks delete)"
  else
    fail "list_topics real contract: expected instrument-status compact and ticks delete, got: $out"
  fi
else
  fail "list_topics real contract exits 0: $(cat "$work/err")"
fi

if out=$(topic_list "$fixtures/topics-ok.yaml" 2>"$work/err"); then
  if printf '%s\n' "$out" | grep -qx 'events-compact 1 1d compact' &&
    printf '%s\n' "$out" | grep -qx 'events 2 1h delete'; then
    pass "list_topics: a missing cleanup is delete, and it does not inherit the topic above"
  else
    fail "list_topics fixture: expected 'events 2 1h delete' after a compact topic, got: $out"
  fi
else
  fail "list_topics fixture exits 0: $(cat "$work/err")"
fi

if topic_list "$fixtures/topics-bad-cleanup.yaml" >/dev/null 2>"$work/err"; then
  fail "list_topics accepted cleanup: snappy"
elif grep -q 'snappy-topic' "$work/err" && grep -q 'snappy' "$work/err"; then
  pass "list_topics fails on a bad cleanup value, naming the topic"
else
  fail "list_topics bad cleanup: the error does not name the topic: $(cat "$work/err")"
fi

# 2. create: a compacted topic is created compacted, and every existing topic gets its policy altered.
if run_script create "$contract" >"$work/out" 2>&1; then
  if grep '^kafka-topics .*--topic instrument-status ' "$log" | grep -q 'cleanup.policy=compact'; then
    pass "create: instrument-status is created with cleanup.policy=compact"
  else
    fail "create: instrument-status create call has no cleanup.policy=compact: $(grep instrument-status "$log")"
  fi
  if grep '^kafka-topics .*--topic ticks ' "$log" | grep -q 'cleanup.policy'; then
    fail "create: ticks is created with a cleanup.policy, expected none"
  else
    pass "create: ticks is created without a cleanup.policy"
  fi
  if grep -q -e 'kafka-configs .*--entity-name instrument-status --add-config cleanup.policy=compact' "$log"; then
    pass "create: instrument-status policy is altered to compact (an existing topic is fixed in place)"
  else
    fail "create: no alter of instrument-status to compact in: $(cat "$log")"
  fi
  if grep -q -e 'kafka-configs .*--entity-name ticks --add-config cleanup.policy=delete' "$log"; then
    pass "create: ticks policy is set to delete"
  else
    fail "create: no alter of ticks to delete in: $(cat "$log")"
  fi
else
  fail "create against the real contract exits 0: $(cat "$work/out")"
fi

# The alter only ever sets cleanup.policy: retention and everything else stay as they are.
if grep '^kafka-configs ' "$log" | grep -v -- '--add-config cleanup\.policy=\(compact\|delete\)$' | grep -q .; then
  fail "create: kafka-configs was called with something other than cleanup.policy: $(grep '^kafka-configs ' "$log")"
else
  pass "create: kafka-configs only sets cleanup.policy"
fi

# A topic without partitions or retention fails before any Kafka call.
printf 'topics:\n  - name: a\n    partitions: 1\n    retention: 1d\n  - name: b\n    partitions: 1\n    cleanup: compact\n' >"$work/no-retention.yaml"
if run_script create "$work/no-retention.yaml" >"$work/out" 2>&1; then
  fail "create accepted a topic without retention"
elif grep -q 'topic b' "$work/out" && [ ! -s "$log" ]; then
  pass "create fails on a topic without retention, naming it, before any Kafka call"
else
  fail "create without retention: $(cat "$work/out"); calls: $(cat "$log")"
fi

# A bad contract stops before any Kafka call.
if run_script create "$fixtures/topics-bad-cleanup.yaml" >/dev/null 2>&1; then
  fail "create accepted a bad cleanup value"
elif [ -s "$log" ]; then
  fail "create called Kafka although the contract is invalid: $(cat "$log")"
else
  pass "create stops before any Kafka call when the contract has a bad cleanup value"
fi

# 3. verify: a compacted topic must say compact, a delete topic must not.
describe events-compact 1 'retention.ms=86400000,cleanup.policy=compact'
describe events 2 'cleanup.policy=delete,retention.ms=3600000'
if run_script verify "$fixtures/topics-ok.yaml" >"$work/out" 2>&1; then
  pass "verify passes when the policies match the contract (delete shown, as after create)"
else
  fail "verify with matching policies: $(cat "$work/out")"
fi

describe events 2 'retention.ms=3600000'
if run_script verify "$fixtures/topics-ok.yaml" >"$work/out" 2>&1; then
  pass "verify passes a delete topic that shows no cleanup.policy (never altered)"
else
  fail "verify with no policy shown on a delete topic: $(cat "$work/out")"
fi

describe events-compact 1 'cleanup.policy=compact,delete,retention.ms=86400000'
if run_script verify "$fixtures/topics-ok.yaml" >"$work/out" 2>&1; then
  fail "verify passed a compact topic whose policy is compact,delete"
elif grep -q 'events-compact' "$work/out" && grep -q 'compact,delete' "$work/out"; then
  pass "verify fails on cleanup.policy=compact,delete, naming the topic and the value"
else
  fail "verify compact,delete: the failure does not name it: $(cat "$work/out")"
fi

describe events-compact 1 'retention.ms=86400000,cleanup.policy=compact'
describe events 2 'cleanup.policy=delete,compact,retention.ms=3600000'
if run_script verify "$fixtures/topics-ok.yaml" >"$work/out" 2>&1; then
  fail "verify passed a delete topic whose policy is delete,compact"
elif grep -q 'topic events:' "$work/out" && grep -q 'delete,compact' "$work/out"; then
  pass "verify fails on a delete topic whose policy is delete,compact, naming it"
else
  fail "verify delete,compact: the failure does not name it: $(cat "$work/out")"
fi

describe events-compact 1 'retention.ms=86400000'
if run_script verify "$fixtures/topics-ok.yaml" >"$work/out" 2>&1; then
  fail "verify passed a compact topic without cleanup.policy=compact"
elif grep -q 'events-compact' "$work/out" && grep -q 'cleanup.policy=compact' "$work/out"; then
  pass "verify fails on a compact topic without cleanup.policy=compact, naming it"
else
  fail "verify compact topic: the failure does not name it: $(cat "$work/out")"
fi

describe events-compact 1 'retention.ms=86400000,cleanup.policy=compact'
describe events 2 'retention.ms=3600000,cleanup.policy=compact'
if run_script verify "$fixtures/topics-ok.yaml" >"$work/out" 2>&1; then
  fail "verify passed a delete topic whose policy is compact"
elif grep -q 'topic events:' "$work/out"; then
  pass "verify fails on a delete topic whose policy is compact, naming it"
else
  fail "verify delete topic: the failure does not name it: $(cat "$work/out")"
fi

if [ "$failures" -gt 0 ]; then
  echo "kafka-topics unit checks: $failures failed" >&2
  exit 1
fi
echo "kafka-topics unit checks: all passed"
