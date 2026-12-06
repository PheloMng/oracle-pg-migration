# Oracle source artifacts

These scripts define the **Acme Retail** sample schema used as the migration source.

## Layout

| Path | Purpose |
|------|---------|
| `retail/01_schema.sql` | Tables and sequences |
| `retail/02_packages.sql` | PL/SQL packages (`pkg_audit`, `pkg_util`, `pkg_catalog`, `pkg_orders`) |
| `retail/03_seed.sql` | Demo data |

Scripts under `retail/` are intended to run as the `RETAIL` application user (see `gvenzl/oracle-xe` `APP_USER`).

## Start Oracle locally

```bash
docker compose --profile oracle up -d oracle
# Wait until healthy (first boot can take 1–3 minutes), then:
docker exec -i opm-oracle sqlplus retail/RetailPass123@//localhost/XEPDB1 \
  < oracle/retail/01_schema.sql
```

If you use the image init hook, mount `oracle/retail` into
`/container-entrypoint-initdb.d/retail` so objects are created as `RETAIL`.

## Conversion traps covered

1. **Packages** — `pkg_orders` / `pkg_util` (PostgreSQL has no package namespace)
2. **Autonomous transactions** — `pkg_audit.log_event`
3. **CONNECT BY** — `pkg_catalog.category_tree`
4. **Empty string = NULL** — `pkg_util.coalesce_blank`, seed customer `CUST-003`
5. **NUMBER semantics** — `line_total` and `unit_price NUMBER(12,4)`
6. **DBMS_OUTPUT** — `pkg_util.emit_debug`
