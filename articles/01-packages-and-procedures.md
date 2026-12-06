# 1. Packages and procedures: the first structural break

Oracle packages group related procedures, functions, types, and package-level state under one namespace. PostgreSQL has schemas and functions — not packages. That sounds cosmetic until you hit three real problems: **OUT parameters**, **package state**, and **overloading habits**.

## What Oracle gives you

```sql
CREATE OR REPLACE PACKAGE pkg_orders AS
    PROCEDURE place_order(
        p_customer_id IN  NUMBER,
        p_product_id  IN  NUMBER,
        p_qty         IN  NUMBER,
        p_order_id    OUT NUMBER,
        p_order_total OUT NUMBER
    );
END pkg_orders;
```

Callers treat `pkg_orders` as a module. Spec and body can be compiled separately. Package variables persist for the session.

## What PostgreSQL expects

There is no `PACKAGE`. The usual mapping is:

| Oracle | PostgreSQL |
|--------|------------|
| Package name | Schema or function name prefix |
| Procedure with OUTs | `RETURNS TABLE (...)` or composite type |
| Package variable | Temp table, session GUC, or app memory |
| Spec/body split | Single `CREATE FUNCTION` (or view + function) |

In this lab, `pkg_orders.place_order` becomes `retail.place_order(...) RETURNS TABLE (order_id BIGINT, order_total NUMERIC)`.

```sql
SELECT * FROM retail.place_order(1000, 5001, 1, NULL);
```

## Conversion pitfalls

1. **Silent package state** — counters, caches, and flags in the package body have no automatic home in PostgreSQL. Search for package-level declarations first; they are easy to miss in static SQL conversion.
2. **OUT-heavy APIs** — JDBC/`CallableStatement` code that binds OUT params must change. Prefer returning a row; it is clearer for ORMs and for `psql`.
3. **Overloaded procedure names** — Oracle resolves overloads by signature. PostgreSQL does too for functions, but mixed procedure/function migrations get messy. Rename aggressively when in doubt (`place_order_v2` is better than a wrong overload).
4. **Transaction control inside packages** — `COMMIT`/`ROLLBACK` inside Oracle procedures is common. In PostgreSQL functions you generally **cannot** commit (except via autonomous tricks). Push transaction boundaries to the application or use procedures in PG11+ carefully.

## Practical approach

1. Inventory every package with `ALL_PROCEDURES` / `ALL_ARGUMENTS`.
2. Split pure functions from stateful procedures.
3. Convert pure functions first — they are easy to test in parity suites.
4. Redesign OUT-parameter procedures as set-returning functions.
5. Document any package state that must become Redis, a table, or app memory.

See `oracle/retail/02_packages.sql` and `postgres/02_routines.sql` for a side-by-side example.
