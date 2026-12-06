# CDC cutover rehearsal

Goal: keep PostgreSQL catching up with Oracle until the cutover window is tiny, then flip writes.

```
Oracle (source) ──Debezium──► Kafka ──sink──► PostgreSQL (target)
                     ▲
                     └── watermark / lag monitored
```

## Artifacts

| File | Purpose |
|------|---------|
| `debezium-oracle.json` | Production-shaped Oracle connector config (requires Oracle XE + LogMiner/XStream privileges) |
| `debezium-postgres-lab.json` | Runnable lab connector against this repo's PostgreSQL (pattern practice without Oracle) |
| `cutover-checklist.md` | Step-by-step go-live checklist |

## Lab path (no Oracle)

```bash
docker compose --profile cdc up -d
./scripts/up.sh
./scripts/register-debezium-pg.sh
```

Produce changes:

```bash
docker compose exec -T postgres \
  psql -U migrator -d retail_pg -c \
  "SELECT * FROM retail.place_order(1000, 5003, 1, 'cdc demo');"
```

Inspect topics via Kafka console consumer or the Connect REST API.

## Production path (with Oracle)

1. Start Oracle profile and load `oracle/retail/*.sql`.
2. Grant LogMiner privileges to the Debezium user.
3. Register `debezium-oracle.json` (edit host/credentials).
4. Run a JDBC/Kafka sink into PostgreSQL `retail.*` tables.
5. Follow `cutover-checklist.md`.
