# Python conventions

Applies to `market-data/dataset-prep/` and `market-data/ml/`. Target: Python 3.13, with `uv` for environments and locking (`pyproject.toml` plus `uv.lock` per folder).

## Layout
```
<folder>/
  pyproject.toml
  src/<package>/      functional core: pure functions (scaling, adapters, generators, models)
                      thin shell: CLI entry points or the service loop that does I/O
  tests/
  Makefile
```

## Rules
| Rule | Why |
|---|---|
| Pure functions for all transforms. I/O only in the CLI and service shell | golden-file and property tests without mocks |
| Prices and quantities are `int` in the E0.2 scale. Parse provider decimals with `decimal.Decimal`, then scale to int. Never `float` | exact round-trips (E2a.1, E2a.2) |
| Every generator takes an explicit seed. The same seed gives byte-identical output | E2a.4, E2a.5 determinism |
| Time is UTC microseconds as `int`. Convert at the edges only | matches the tick format |
| Type hints everywhere; strict type checking in CI | fewer silent shape bugs |

## Testing
pytest. Hypothesis (MPL-2.0) for property tests. Golden files for adapters (small real samples committed under the tests folder, with their source and license noted). `make test` runs `uv run pytest`.

## Tooling
ruff (lint and format), and mypy or pyright (strict). `make lint` runs them.

## Gotchas
