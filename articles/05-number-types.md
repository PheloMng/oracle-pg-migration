# 5. NUMBER without scale: precision debt

Oracle `NUMBER` is a decimal floating type. Declared as `NUMBER(p,s)` it is constrained; declared as bare `NUMBER` it accepts a huge range. Developers often use bare `NUMBER` for counters, flags, money, and keys alike.

PostgreSQL forces a clearer choice: `SMALLINT` / `INTEGER` / `BIGINT` / `NUMERIC(p,s)` / `DOUBLE PRECISION`.

## Why money migrates badly

```sql
-- Oracle
v_subtotal NUMBER;
v_subtotal := p_unit_price * p_qty;
```

Depending on intermediate precision and `ROUND`/`TRUNC` habits, totals can differ by cents after migration — fatal for invoicing and reconciliations.

In the lab, prices use `NUMBER(12,4)` / `NUMERIC(12,4)` and `line_total` rounds to 4 decimal places explicitly:

```sql
SELECT retail.line_total(8999.9900, 2, 0.1500);
-- 20699.9770
```

Parity tests lock that value so accidental type changes fail CI.

## Mapping guide

| Oracle | Prefer in PostgreSQL | When |
|--------|----------------------|------|
| `NUMBER(1)` flag | `BOOLEAN` or `SMALLINT` | Y/N style flags |
| `NUMBER(10)` id | `BIGINT` | Surrogate keys |
| `NUMBER(12,4)` money | `NUMERIC(12,4)` | Currency amounts |
| `NUMBER` bare | Investigate | Never guess — sample data |
| `FLOAT` / `BINARY_DOUBLE` | `DOUBLE PRECISION` | Scientific, not money |

## Assessment steps

1. Extract `ALL_TAB_COLUMNS` where `data_type = 'NUMBER'`.
2. Split columns into keys, money, quantities, and flags.
3. For bare `NUMBER`, sample `MAX(ABS(col))` and scale of fractional part.
4. Fix `ROUND`/`TRUNC` semantics in converted functions before bulk load.
5. Add checksum comparisons on money aggregates during CDC dual-run.

Licence savings get the board's attention. Cent-level drift gets the finance team's attention — usually after go-live. Pin your numerics early.
