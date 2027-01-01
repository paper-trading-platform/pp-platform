"""Builds docs/database/schema.sql, the whole database layout as if it lived in one PostgreSQL database.

Run from the umbrella root, after producing the two EF scripts:

    (cd trading/ledger && dotnet ef migrations script 0 --project src/Ledger.Api -o ../../ledger.sql)
    (cd identity-edge/auth && dotnet ef migrations script 0 --project src/Auth.Api -o ../../auth.sql)
    (cd market-data/market-data-api && dotnet ef migrations script 0 --project src/MarketData.Api -o ../../marketdata.sql)
    python docs/database/build-schema.py auth.sql ledger.sql marketdata.sql

The ticks part is concatenated from market-data/tick-writer/migrations/*.sql. Nothing is written by hand: when a
migration changes, run this again and commit the new schema.sql.
"""

import os
import re
import sys

ROOT = "./"
AUTH_SQL, LEDGER_SQL, MARKETDATA_SQL = sys.argv[1], sys.argv[2], sys.argv[3]


def ef_sql(path):
    s = open(path, encoding="utf-8-sig", newline="").read().replace("\r\n", "\n")
    # drop the migration-history bookkeeping and the transaction wrapper: they belong to EF, not to the schema
    s = re.sub(r'CREATE TABLE IF NOT EXISTS "__EFMigrationsHistory".*?\);\n', "", s, flags=re.S)
    s = re.sub(r'INSERT INTO "__EFMigrationsHistory".*?;\n', "", s, flags=re.S)
    s = s.replace("START TRANSACTION;\n", "").replace("COMMIT;\n", "")
    # a statement written by hand in a migration (migrationBuilder.Sql) may have no terminator: EF runs it alone, but in one script it must end in `;`
    blocks = [b.rstrip() for b in s.strip().split("\n\n")]
    blocks = [b if not b or b.endswith(";") or b.lstrip().startswith("--") else b + ";" for b in blocks]
    return "\n\n".join(blocks) + "\n"


def file_sql(path):
    return open(path, encoding="utf-8", newline="").read().replace("\r\n", "\n").strip() + "\n"


HEADER = """-- Paper-trading platform: the whole database layout as if it lived in ONE PostgreSQL database.
--
-- GENERATED from the real migrations, not written by hand (docs/database/build-schema.py):
--   auth    <- identity-edge/auth   EF Core migration `Initial` (dotnet ef migrations script 0)
--   ledger  <- trading/ledger       EF Core migration `Initial` (dotnet ef migrations script 0)
--   marketdata <- market-data/market-data-api EF Core migration `Initial` (dotnet ef migrations script 0)
--   ticks   <- market-data/tick-writer/migrations/0001..0003 (plain SQL)
-- The EF bookkeeping table (__EFMigrationsHistory) is left out.
--
-- In the running system these are FOUR separate databases (auth, ledger, marketdata, ticks) owned by three services; no
-- service reads another's tables (ADR-003). This file merges them only for documentation and for reuse in another
-- project. Needs PostgreSQL 17 with the TimescaleDB extension (the ticks part). Run it on an empty database.
-- Verified by applying it to timescale/timescaledb:2.17.2-pg17 (2026-11-22).

CREATE EXTENSION IF NOT EXISTS timescaledb;
"""


def banner(title):
    line = "-- " + "=" * 76
    return f"\n{line}\n-- {title}\n{line}\n"


parts = [HEADER]
parts.append(banner("AUTH (identity-edge/auth)"))
parts.append(ef_sql(AUTH_SQL))
parts.append(banner("LEDGER (trading/ledger): the money path"))
parts.append(ef_sql(LEDGER_SQL))
parts.append(banner("MARKETDATA (market-data/market-data-api): instruments and their search indexes"))
parts.append(ef_sql(MARKETDATA_SQL))
parts.append(banner("TICKS (market-data/tick-writer): TimescaleDB hypertable, bars as continuous aggregates"))
for n in sorted(os.listdir(ROOT + "market-data/tick-writer/migrations")):
    if n.endswith(".sql"):
        parts.append(f"\n-- ---- {n} ----\n")
        parts.append(file_sql(ROOT + "market-data/tick-writer/migrations/" + n))

out = ROOT + "docs/database/schema.sql"
open(out, "w", encoding="utf-8", newline="\n").write("".join(parts))
print("written", out)
