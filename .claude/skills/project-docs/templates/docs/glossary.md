# Glossary
<!-- agent-kit 1.7: template glossary -->

<!-- The project's own words: domain terms, internal names, and technical patterns the code relies on. One line each, alphabetical. Agents and new people read this before anything else in an unfamiliar project. Define a term the first time a spec, report or feature doc uses it, and add it here in the same change. Point at the code or feature doc that owns the concept. -->

| Term | Meaning | Where it lives |
|---|---|---|
| <e.g. Order> | <a customer's purchase, from checkout until delivery or cancellation> | `features/orders.md` |
| <e.g. Outbox> | <a table of messages written in the same transaction as the data change, then sent by a worker, so nothing is lost if sending fails> | `features/notifications.md` |
