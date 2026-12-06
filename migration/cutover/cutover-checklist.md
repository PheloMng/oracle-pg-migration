# Cutover checklist

## T-7 days

- [ ] Schema conversion complete; parity tests green on staging
- [ ] Initial bulk load finished; row counts match within agreed tolerance
- [ ] CDC lag measured under peak-like load (< agreed SLA, e.g. 5s)
- [ ] Rollback plan written (re-point apps to Oracle)
- [ ] Observability: lag dashboard, dead-letter queue, reconcile job

## T-1 day

- [ ] Freeze non-essential DDL on Oracle
- [ ] Confirm sink idempotency (primary keys / upserts)
- [ ] Dry-run read cutover for one low-risk service
- [ ] Communicate maintenance window

## Cutover window

1. Stop application writes to Oracle (maintenance mode / queue writers).
2. Wait for CDC lag → 0; note final SCN / watermark in `migration_watermarks`.
3. Run final reconcile (counts + checksum sample of hot tables).
4. Enable writes to PostgreSQL.
5. Smoke-test `place_order` / critical paths.
6. Monitor error rates for 30–60 minutes before declaring success.

## Abort criteria

- Lag does not drain within the window
- Reconcile mismatch above tolerance
- Critical transaction path fails smoke tests

If aborting: re-enable Oracle writes, leave PostgreSQL as warm standby, schedule RCA.
