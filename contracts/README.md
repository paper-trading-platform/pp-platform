# contracts

Shared contracts: tick format, Kafka event schemas, OpenAPI.

Scope, strategy, work packages and the gate are in [AGENTS.md](AGENTS.md). Project-wide rules: [constitution](../docs/CONSTITUTION.md).

## Releases and pins
Released so far: `contracts/v0.1.0` (tick file and events, E0.2 and E0.3), `v0.2.0` (plus OpenAPI, E0.5), `v0.3.0` (plus permissions, E0.12) and `v0.4.0` (plus the instrument seed file in `instruments/` and the replay-clock wording of the bars and read-model texts, E0.14) and `v0.4.1` (fixes the tick validator, which rejected valid prices and quantities such as `0.50000000`, E0.17).

A git tag `contracts/vX.Y.Z` on the umbrella (pp-platform) is an immutable contract release. There is no bundle to download: the tag is the release ([E0.10](../docs/wp/E0.10.md)).

A domain repo pins the release it builds against in its `contracts.version` file: **one line, `contracts/vX.Y.Z`, exact (no range, suffix or checksum), ending in one LF.** From the umbrella, `make -C contracts check-pins` checks the pin of every repo in `repos.json` (the format, and that the tag exists).

In a domain repo's CI, get the contracts of the pinned release by checking out pp-platform at that tag with the read-only token, then read `contracts/` from the checkout. The pilot workflow is `.github/workflows/ci-contracts-pin.yml` in pp-market-data ([E0.6-md](../docs/wp/E0.6-md.md)); the core of it is:

```yaml
- uses: actions/checkout@<SHA pinned, as in the umbrella>
  with:
    repository: paper-trading-platform/pp-platform
    ref: refs/tags/<the validated pin>
    token: ${{ secrets.CONTRACTS_READ_TOKEN }}
    path: pp-platform
    sparse-checkout: contracts
# the contracts of the pinned release are now in pp-platform/contracts/
```

`CONTRACTS_READ_TOKEN` is an Actions secret (set in each domain repo) holding a fine-grained token with read access to pp-platform only; the owner creates it. Where each repo's CI places the clone is decided in that repo's CI WP. A bundle with checksums is deferred until it is needed.
