# 2. Autonomous transactions: why audit logs disappear after migration

Oracle's `PRAGMA AUTONOMOUS_TRANSACTION` starts a subtransaction that can `COMMIT` independently of the caller. Teams use it for audit trails, error logging, and progress tables — exactly the rows you still want when the business transaction rolls back.

## The Oracle pattern

```sql
PROCEDURE log_event(...) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
BEGIN
    INSERT INTO audit_log (...);
    COMMIT;
END;
```

If `place_order` fails later and rolls back, the audit row **stays**.

## What happens if you translate naively

A straight port to a PostgreSQL function:

```sql
INSERT INTO audit_log ...;
-- no commit available inside a function
```

When the outer `ROLLBACK` happens, the audit insert rolls back too. Your reject/error telemetry silently vanishes — often noticed only in production.

## PostgreSQL options

| Approach | Pros | Cons |
|----------|------|------|
| Second DB session from the app | Clear, explicit | Requires app change |
| `dblink` / `postgres_fdw` loopback | Keeps logic in SQL | Extension, security hardening |
| `pg_background` / queue table + worker | Decouples logging | Async; more moving parts |
| External logger (OpenTelemetry, etc.) | Best for ops | Leaves DB |

This lab implements both:

- `retail.audit_log_event` — same transaction (simple default)
- `retail.audit_log_event_autonomous` — `dblink` loopback when you need Oracle-like survival across rollback

## How to find them before they bite

```sql
-- Oracle inventory
SELECT owner, object_name, procedure_name
FROM all_procedures
WHERE object_name IN (
  SELECT object_name FROM all_source
  WHERE UPPER(text) LIKE '%AUTONOMOUS_TRANSACTION%'
);
```

For every hit, ask: **must this row survive a rollback?** If yes, do not leave it as a normal insert in a PostgreSQL function.

## Cutover advice

During dual-run, compare audit counts after forced failures. If PostgreSQL under-reports rejects, you dropped autonomy. Fix that before go-live — migration assessments that skip this create production blind spots.
