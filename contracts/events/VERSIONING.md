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
