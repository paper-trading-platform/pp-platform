# ADR-004: Current LTS and stable toolchains, pinned per folder
<!-- agent-kit 1.7: template adr -->

Status: Accepted · Date: 2026-11-03

## Context
When this was decided, the owner's machine had .NET 8 (support ends 2026-11-10), Node 18 (end of life) and no Go. The project runs for about two months. Starting on versions that are about to lose support would cost an upgrade mid-project.

## Options considered
| Option | Pros | Cons |
|---|---|---|
| Current LTS and stable: .NET 10 LTS, current stable Go, the current Node LTS, the current Angular major, Python 3.13 | supported for the whole project; matches current agent knowledge | installs needed |
| Stay on the installed versions | nothing to install | .NET 8 and Node 18 out of support; Go missing anyway |

## Decision
.NET 10 (LTS), the current stable Go, the current Node.js LTS line, the current Angular major supported on it, and Python 3.13 with uv. Each folder pins its exact version in its first WP (`global.json`, the `go.mod` toolchain line, `.nvmrc` plus package.json engines, `.python-version`), and CI uses the same pins.

## Consequences
Every team member installs these before the first build WP. [context.md](../context.md) tracks what is installed where.

## Revisit if
A library we need does not support the pinned version.
