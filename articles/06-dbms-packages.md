# 6. DBMS_* packages: replace the standard library

Oracle ships a large PL/SQL standard library (`DBMS_OUTPUT`, `DBMS_APPLICATION_INFO`, `DBMS_JOB`/`DBMS_SCHEDULER`, `DBMS_LOB`, `UTL_FILE`, `UTL_HTTP`, …). PostgreSQL has counterparts for some, extensions for others, and “move it to the app” for the rest.

## Inventory first

```sql
SELECT owner, name, type, COUNT(*) AS lines
FROM all_source
WHERE UPPER(text) LIKE '%DBMS_%'
   OR UPPER(text) LIKE '%UTL_%'
GROUP BY owner, name, type
ORDER BY lines DESC;
```

You are looking for dependency clusters, not one-off `DBMS_OUTPUT` calls.

## Common replacements

| Oracle | PostgreSQL approach |
|--------|---------------------|
| `DBMS_OUTPUT.PUT_LINE` | `RAISE NOTICE`, app logger |
| `DBMS_APPLICATION_INFO` | `application_name`, metrics labels |
| `DBMS_SCHEDULER` | pg_cron, OS cron, Airflow/Argo CronWorkflow |
| `DBMS_LOB` | `bytea` / Large Objects / external object storage |
| `UTL_FILE` | App filesystem access, or S3 — avoid DB-local files |
| `UTL_HTTP` | App HTTP client; rarely `http` extension |
| `DBMS_CRYPTO` | `pgcrypto` |
| `DBMS_RANDOM` | `random()` / `gen_random_uuid()` |
| `DBMS_SQL` dynamic SQL | `EXECUTE` in PL/pgSQL (careful with injection) |
| `DBMS_METADATA` | `pg_dump`, catalog queries |

In this lab, `pkg_util.emit_debug` maps `DBMS_OUTPUT` to `RAISE NOTICE`.

## Scheduling and GitOps

If you already run Kubernetes with Argo CD / Argo Workflows, prefer **moving jobs out of the database** during migration:

- Oracle `DBMS_SCHEDULER` job → Argo `CronWorkflow` or external worker
- Keep the database for state; let the platform own retries, alerts, and deploy hooks

That aligns with a GitOps operating model and avoids re-implementing a scheduler inside PostgreSQL unless you truly need `pg_cron`.

## Risk ranking

1. **File and network I/O in PL/SQL** — security and portability traps; rewrite in the app.
2. **Job scheduling** — easy to forget; missed jobs mean missed money.
3. **LOB-heavy code** — storage and streaming semantics differ.
4. **DBMS_OUTPUT** — low risk; noisy but not load-bearing.

## Delivery tip

In assessments, price DBMS_* remediation as its own workstream. Tools that auto-convert SQL will leave most of this untouched. The conversion is unfinished until the standard-library dependency graph is closed.
