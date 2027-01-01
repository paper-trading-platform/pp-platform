#!/bin/sh
# Creates (default) or verifies (`verify`) every topic in contracts/events/topics.yaml.
# Runs inside the kafka image as the kafka-init service; `check.sh` calls the verify mode.
set -eu

mode=${1:-create}
# KAFKA_BIN and KAFKA_TOPICS_FILE exist for the unit checks (tests/kafka-topics.sh); the image uses the defaults.
kafka_bin=${KAFKA_BIN:-/opt/kafka/bin}
kafka_topics=$kafka_bin/kafka-topics.sh
kafka_configs=$kafka_bin/kafka-configs.sh
bootstrap=kafka:9092
topics_file=${KAFKA_TOPICS_FILE:-/contracts/topics.yaml}

die() {
  echo "FAIL $*" >&2
  exit 1
}

# Prints "name partitions retention cleanup" per topic, e.g. "ticks 6 7d delete". A missing `cleanup:`
# is delete (Kafka's default); any other value than delete or compact, or a missing partitions or
# retention, fails, naming the topic.
list_topics() {
  awk '
    function emit() {
      if (name == "") return;
      if (partitions == "" || retention == "") {
        print "FAIL topic " name ": partitions and retention are required" | "cat 1>&2";
        name = "";
        exit 1;
      }
      if (cleanup == "") cleanup = "delete";
      if (cleanup != "delete" && cleanup != "compact") {
        print "FAIL topic " name ": invalid cleanup \"" cleanup "\" (use delete or compact)" | "cat 1>&2";
        name = "";
        exit 1;
      }
      print name, partitions, retention, cleanup;
    }
    /^  - name:/ {
      emit();
      name = $3; partitions = ""; retention = ""; cleanup = "";
    }
    /^    partitions:/ { partitions = $2 }
    /^    retention:/ { retention = $2 }
    /^    cleanup:/ { cleanup = $2; if (cleanup == "") cleanup = "(empty)" }
    END { emit() }
  ' "$topics_file"
}

# "7d" -> milliseconds. The contract allows d, h, m and s.
retention_to_ms() {
  topic=$1
  retention=$2
  number=${retention%?}
  case "$number" in
    ""|*[!0-9]*) die "invalid retention for $topic: $retention" ;;
  esac
  case "$retention" in
    *d) echo $((number * 24 * 60 * 60 * 1000)) ;;
    *h) echo $((number * 60 * 60 * 1000)) ;;
    *m) echo $((number * 60 * 1000)) ;;
    *s) echo $((number * 1000)) ;;
    *) die "unsupported retention format for $topic: $retention" ;;
  esac
}

# Local-only override: E0.4 caps replay storage on `ticks` below E0.3's production retention.
expected_retention_ms() {
  if [ "$1" = ticks ]; then
    echo "$KAFKA_TICKS_RETENTION_MS"
  else
    retention_to_ms "$1" "$2"
  fi
}

# A new topic is created with its policy. `--if-not-exists` ignores --config for a topic that already
# exists, so the policy is always set again with --alter: an existing topic is fixed in place, never deleted.
create_topic() {
  topic=$1
  partitions=$2
  retention_ms=$(expected_retention_ms "$topic" "$3")
  policy=$4

  set -- --config "retention.ms=$retention_ms"
  if [ "$topic" = ticks ]; then
    set -- "$@" --config "retention.bytes=$KAFKA_TICKS_RETENTION_BYTES"
  fi
  if [ "$policy" = compact ]; then
    set -- "$@" --config "cleanup.policy=compact"
  fi

  "$kafka_topics" --bootstrap-server "$bootstrap" --create --if-not-exists \
    --topic "$topic" --partitions "$partitions" \
    --replication-factor "$KAFKA_TOPIC_REPLICATION_FACTOR" "$@" </dev/null
  "$kafka_configs" --bootstrap-server "$bootstrap" --alter --entity-type topics \
    --entity-name "$topic" --add-config "cleanup.policy=$policy" </dev/null
}

# The exact cleanup.policy value from --describe output, empty when Kafka shows none. The configs are one
# comma-separated list in which a list value (compact,delete) has commas too: the value ends at the first
# element that holds an `=` (the next config).
policy_of() {
  awk '
    match($0, /cleanup\.policy=[^ \t]*/) {
      n = split(substr($0, RSTART + 15, RLENGTH - 15), parts, ",")
      out = parts[1]
      for (i = 2; i <= n && parts[i] !~ /=/; i++) out = out "," parts[i]
      print out
      exit
    }'
}

verify_topic() {
  topic=$1
  partitions=$2
  retention_ms=$(expected_retention_ms "$topic" "$3")
  policy=$4

  details=$("$kafka_topics" --bootstrap-server "$bootstrap" --describe --topic "$topic" </dev/null) ||
    die "topic $topic does not exist"

  echo "$details" | grep -Eq "PartitionCount: $partitions([[:space:]]|$)" ||
    die "topic $topic: expected $partitions partitions, found: $(echo "$details" | head -n 1)"
  echo "$details" | grep -Eq "retention\.ms=$retention_ms(,|[[:space:]]|$)" ||
    die "topic $topic: expected retention.ms=$retention_ms, found: $(echo "$details" | head -n 1)
     (retention is not altered: after changing retention in .env or the contract, run make nuke or alter the topic)"
  if [ "$topic" = ticks ]; then
    echo "$details" | grep -Eq "retention\.bytes=$KAFKA_TICKS_RETENTION_BYTES(,|[[:space:]]|$)" ||
      die "topic ticks: expected retention.bytes=$KAFKA_TICKS_RETENTION_BYTES"
  fi
  # The value must be exactly the contract's: `compact,delete` is neither. --describe omits a default, so a
  # delete topic that was never altered shows no cleanup.policy; after `create` it shows cleanup.policy=delete.
  actual=$(echo "$details" | policy_of)
  if [ "$policy" = compact ]; then
    [ "$actual" = compact ] ||
      die "topic $topic: expected cleanup.policy=compact, found: ${actual:-none}
     (run make -C deploy up, which sets the policy in place)"
  elif [ -n "$actual" ] && [ "$actual" != delete ]; then
    die "topic $topic: expected cleanup.policy=delete, found: $actual"
  fi
  echo "OK   topic $topic: $partitions partitions, retention.ms=$retention_ms, cleanup.policy=$policy"
}

case "$mode" in
  create | verify) ;;
  *) die "unknown mode '$mode' (use create or verify)" ;;
esac
# Sourcing this file (KAFKA_TOPICS_LIB=1) gives the functions only, for tests/kafka-topics.sh. Never set it
# for kafka-init: a script that is run (not sourced) ends here with status 0 and creates nothing.
if [ "${KAFKA_TOPICS_LIB:-}" = 1 ]; then
  return 0
fi
test -x "$kafka_topics" || die "$kafka_topics not found"
test -x "$kafka_configs" || die "$kafka_configs not found"

# A here-document (not a pipe) keeps the loop in this shell, so `die` stops the script.
topics=$(list_topics)
test -n "$topics" || die "no topics found in $topics_file"
while read -r topic partitions retention cleanup; do
  "${mode}_topic" "$topic" "$partitions" "$retention" "$cleanup"
done <<LIST
$topics
LIST
