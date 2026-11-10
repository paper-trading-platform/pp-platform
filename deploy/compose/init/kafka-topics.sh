#!/bin/sh
# Creates (default) or verifies (`verify`) every topic in contracts/events/topics.yaml.
# Runs inside the kafka image as the kafka-init service; `check.sh` calls the verify mode.
set -eu

mode=${1:-create}
kafka_topics=/opt/kafka/bin/kafka-topics.sh
bootstrap=kafka:9092
topics_file=/contracts/topics.yaml

die() {
  echo "FAIL $*" >&2
  exit 1
}

# Prints "name partitions retention" per topic, e.g. "ticks 3 7d".
list_topics() {
  awk '
    /^  - name:/ {
      if (name != "") print name, partitions, retention;
      name = $3; partitions = ""; retention = "";
    }
    /^    partitions:/ { partitions = $2 }
    /^    retention:/ { retention = $2 }
    END { if (name != "") print name, partitions, retention }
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

create_topic() {
  topic=$1
  partitions=$2
  retention_ms=$(expected_retention_ms "$topic" "$3")

  set -- --config "retention.ms=$retention_ms"
  if [ "$topic" = ticks ]; then
    set -- "$@" --config "retention.bytes=$KAFKA_TICKS_RETENTION_BYTES"
  fi

  "$kafka_topics" --bootstrap-server "$bootstrap" --create --if-not-exists \
    --topic "$topic" --partitions "$partitions" \
    --replication-factor "$KAFKA_TOPIC_REPLICATION_FACTOR" "$@" </dev/null
}

verify_topic() {
  topic=$1
  partitions=$2
  retention_ms=$(expected_retention_ms "$topic" "$3")

  details=$("$kafka_topics" --bootstrap-server "$bootstrap" --describe --topic "$topic" </dev/null) ||
    die "topic $topic does not exist"

  echo "$details" | grep -Eq "PartitionCount: $partitions([[:space:]]|$)" ||
    die "topic $topic: expected $partitions partitions, found: $(echo "$details" | head -n 1)"
  echo "$details" | grep -Eq "retention\.ms=$retention_ms(,|[[:space:]]|$)" ||
    die "topic $topic: expected retention.ms=$retention_ms, found: $(echo "$details" | head -n 1)
     (topics are created, never altered: after changing retention in .env or the contract, run make nuke or alter the topic)"
  if [ "$topic" = ticks ]; then
    echo "$details" | grep -Eq "retention\.bytes=$KAFKA_TICKS_RETENTION_BYTES(,|[[:space:]]|$)" ||
      die "topic ticks: expected retention.bytes=$KAFKA_TICKS_RETENTION_BYTES"
  fi
  echo "OK   topic $topic: $partitions partitions, retention.ms=$retention_ms"
}

case "$mode" in
  create | verify) ;;
  *) die "unknown mode '$mode' (use create or verify)" ;;
esac
test -x "$kafka_topics" || die "$kafka_topics not found"

# A here-document (not a pipe) keeps the loop in this shell, so `die` stops the script.
topics=$(list_topics)
test -n "$topics" || die "no topics found in $topics_file"
while read -r topic partitions retention; do
  "${mode}_topic" "$topic" "$partitions" "$retention"
done <<EOF
$topics
EOF
