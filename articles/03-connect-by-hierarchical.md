# 3. CONNECT BY → WITH RECURSIVE

Hierarchical queries are one of the most visible SQL dialect breaks. Oracle's `CONNECT BY` is compact and everywhere in ERP-style schemas (org charts, product categories, account trees). PostgreSQL uses standard recursive CTEs.

## Oracle

```sql
SELECT category_id, category_name, LEVEL AS depth,
       SYS_CONNECT_BY_PATH(category_name, ' > ') AS path
FROM product_categories
START WITH parent_id IS NULL
CONNECT BY PRIOR category_id = parent_id
ORDER SIBLINGS BY category_name;
```

## PostgreSQL

```sql
WITH RECURSIVE tree AS (
    SELECT category_id, category_name, 1 AS depth,
           (' > ' || category_name) AS path
    FROM product_categories
    WHERE parent_id IS NULL
    UNION ALL
    SELECT c.category_id, c.category_name, t.depth + 1,
           t.path || ' > ' || c.category_name
    FROM product_categories c
    JOIN tree t ON c.parent_id = t.category_id
)
SELECT * FROM tree ORDER BY path;
```

The lab wraps this as `retail.category_tree()` and `retail.is_descendant()`.

## Subtle differences

1. **Cycle detection** — Oracle can error on loops; in PostgreSQL you must add cycle guards (`CYCLE` clause in newer versions, or track visited ids).
2. **`ORDER SIBLINGS BY`** — not built into recursive CTEs the same way; sort with path keys or materialized order columns.
3. **`LEVEL` / `CONNECT_BY_ISLEAF` / `CONNECT_BY_ROOT`** — re-implement explicitly.
4. **Performance** — deep trees need indexes on `parent_id` and sometimes a closure table for hot paths.

## Migration tactic

- Search source for `CONNECT BY`, `START WITH`, `SYS_CONNECT_BY_PATH`.
- Convert to recursive CTEs or introduce a **closure table** if the hierarchy is read-heavy.
- Add parity tests that assert depths, paths, and descendant checks (see `tests/sql/01_parity_checks.sql`).

Hierarchical SQL is rarely the volume bottleneck, but wrong trees corrupt pricing, permissions, and reporting. Treat it as correctness-critical, not cosmetic.
