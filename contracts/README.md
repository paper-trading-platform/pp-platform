# contracts

Shared contracts: tick format, Kafka event schemas, OpenAPI.

Scope, strategy, work packages and the gate are in [AGENTS.md](AGENTS.md). Project-wide rules: [constitution](../docs/CONSTITUTION.md).

## Releases and pins
A git tag `contracts/vX.Y.Z` on the umbrella (pp-platform) is an immutable contract release. There is no bundle to download: the tag is the release ([E0.10](../docs/wp/E0.10.md)).

A domain repo pins the release it builds against in its `contracts.version` file: **one line, `contracts/vX.Y.Z`, exact (no range, suffix or checksum), ending in one LF.** From the umbrella, `make -C contracts check-pins` checks the pin of every repo in `repos.json` (the format, and that the tag exists).

In a domain repo's CI, get the contracts of the pinned release by cloning pp-platform at that tag with the read-only token, then read `contracts/` from the clone:

```bash
git -c http.extraheader="AUTHORIZATION: bearer $CONTRACTS_READ_TOKEN" \
  clone --depth 1 --branch "$(cat contracts.version)" \
  https://github.com/paper-trading-platform/pp-platform.git pp-platform
# the contracts of the pinned release are now in pp-platform/contracts/
```

`CONTRACTS_READ_TOKEN` is an organization Actions secret holding a fine-grained token with read access to pp-platform only; the owner creates it. Where each repo's CI places the clone is decided in that repo's CI WP. A bundle with checksums is deferred until it is needed.
