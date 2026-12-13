# Event contract versioning

Within a version, producers may add only optional fields. Consumers parse leniently and
ignore fields they do not recognise. Published producer examples are validated against
the closed schemas in this folder, so accidental fields fail before publication.

A breaking change increments the event `version`; consumers accept the old and new
versions until the producer stops emitting the old version. Kafka topic names never
change. Event schemas remain versioned files so that each supported shape is explicit.

`order-events.payload.sequence` is the globally increasing ledger outbox row id. Since
Kafka keys `order-events` by `accountId` (the auth user UUID), it also rises across each
account's event stream. It is not a per-process counter.

`instrument-status` (E17.1, ADR-018) carries the status of an instrument that an admin disabled
or enabled. Delivery is at least once and in order per symbol (the key). `payload.statusVersion`
rises per symbol, so a consumer ignores an event whose `statusVersion` is not higher than the one
it holds; that makes redelivery and stale events harmless. The topic is compacted
(`cleanup: compact` in `topics.yaml`): a consumer that starts from the beginning gets the latest
status of every instrument that ever changed. **An instrument that never changed has no event and
is `active`**, the status from the seed file (E0.14). market-data-api publishes only when the
status actually changes; a repeated disable or enable publishes nothing.

What the producer and the consumer of `instrument-status` must do, so the rules above hold:
- **market-data-api** stores `statusVersion` with the status, raised in the same transaction as the
  change, so it never goes back after a restart; and publishes through a mechanism that survives a crash
  between the commit and the send (an outbox, as the ledger does for `order-events`). A change that is
  committed but never published would leave the ledger trading a disabled instrument (E17.4).
- **The ledger** reads the topic from the beginning and is not ready (refuses orders) until it has caught
  up to the end offset it saw at start, so it never accepts an order on a stale copy (E17.5).
- **Compaction is a topic setting** (`cleanup.policy=compact`) that the topic-creation script must apply;
  with plain retention, a status older than the retention would vanish and "absent means active" would be
  wrong. Until deploy sets it, this guarantee does not hold (a deploy follow-up, needed before E17.5).
