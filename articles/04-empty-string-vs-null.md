# 4. Empty string vs NULL: the silent data mutation

Oracle **does not distinguish** `''` from `NULL` for `VARCHAR2`. PostgreSQL **does**. This single fact causes more “mystery” production bugs after migration than almost any other type issue.

## Demonstrate it

**Oracle**

```sql
SELECT CASE WHEN '' IS NULL THEN 'NULL' ELSE 'EMPTY' END FROM dual;
-- NULL
```

**PostgreSQL**

```sql
SELECT CASE WHEN '' IS NULL THEN 'NULL' ELSE 'EMPTY' END;
-- EMPTY
```

In this lab, customer `CUST-003` is seeded with `email = ''`. On Oracle that email is stored/treated as NULL. On PostgreSQL it remains an empty string — see the parity check in `tests/sql/01_parity_checks.sql`.

## Where it breaks

- `WHERE email IS NULL` suddenly returns fewer rows
- Unique constraints: Oracle allows multiple “empty” values as NULLs; PostgreSQL allows only one `''` if the column is unique
- Application code that uses `""` hoping for NULL semantics
- ETL tools that preserve empty strings during unload/load

## Conversion pattern

At the boundary, normalise deliberately:

```sql
CREATE FUNCTION util_coalesce_blank(p_value TEXT, p_fallback TEXT)
RETURNS TEXT
LANGUAGE sql IMMUTABLE AS $$
  SELECT COALESCE(NULLIF(BTRIM(p_value), ''), p_fallback);
$$;
```

Or, during data load:

```sql
UPDATE customers SET email = NULLIF(email, '');
```

## Decision you must make

Pick one policy and document it:

1. **Oracle-compatible**: coerce `''` → `NULL` on write (triggers or app layer)
2. **PostgreSQL-native**: distinguish blank and NULL; fix queries and constraints

Sitting in the middle — some tables coerced, some not — is how reporting and APIs drift. Put the policy in the migration assessment, not in a hot-fix patch.
