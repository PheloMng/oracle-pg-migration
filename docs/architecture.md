# Architecture

## Lab topology

```
┌─────────────────┐     optional      ┌──────────────────────────┐
│  Oracle XE      │◄──profile:oracle──┤  docker compose          │
│  RETAIL schema  │                   │                          │
└────────┬────────┘                   │  ┌────────────────────┐  │
         │ CDC (Debezium)             │  │ PostgreSQL 16      │  │
         ▼                            │  │ schema: retail     │  │
┌─────────────────┐   profile:cdc     │  │ wal_level=logical  │  │
│ Kafka + Connect │◄──────────────────┤  └────────────────────┘  │
└────────┬────────┘                   └──────────────────────────┘
         │
         ▼
   sink / consumers
```

## What is always runnable

- PostgreSQL with converted schema, routines, seed data
- SQL parity tests (`scripts/run-tests.sh`)
- Optional Debezium PostgreSQL connector to rehearse CDC patterns

## What is optional

- Oracle XE profile for source fidelity
- Full Oracle → Kafka → PostgreSQL pipeline (needs LogMiner grants + sink)

## Design choices

1. **Schema `retail`** replaces Oracle package namespaces.
2. **Explicit `NUMERIC(p,s)`** on money columns.
3. **Recursive CTEs** replace `CONNECT BY`.
4. **Audit autonomy** documented and optionally implemented via `dblink`.
5. **Empty-string policy** demonstrated rather than hidden.
