-- Parity / behaviour checks against the converted PostgreSQL lab.
-- Run: psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f tests/sql/01_parity_checks.sql

\set ON_ERROR_STOP on
SET search_path TO retail, public;

DO $$
DECLARE
    v_total NUMERIC;
    v_order_id BIGINT;
    v_order_total NUMERIC;
    v_depth INT;
    v_blank TEXT;
    v_audit_before BIGINT;
    v_audit_after BIGINT;
    v_phone TEXT;
BEGIN
    -- 1) line_total NUMBER rounding
    v_total := line_total(8999.9900, 2, 0.1500);
    IF v_total <> 20699.9770 THEN
        RAISE EXCEPTION 'line_total mismatch: got %', v_total;
    END IF;
    RAISE NOTICE 'PASS line_total = %', v_total;

    -- 2) empty-string handling via util_coalesce_blank
    v_blank := util_coalesce_blank('', 'No notes');
    IF v_blank <> 'No notes' THEN
        RAISE EXCEPTION 'coalesce_blank failed for empty string';
    END IF;
    v_blank := util_coalesce_blank('  ', 'No notes');
    IF v_blank <> 'No notes' THEN
        RAISE EXCEPTION 'coalesce_blank failed for whitespace';
    END IF;
    RAISE NOTICE 'PASS util_coalesce_blank';

    -- 3) seeded empty email is NOT NULL in PostgreSQL (trap demo)
    SELECT email INTO v_phone FROM customers WHERE customer_code = 'CUST-003';
    IF v_phone IS NULL THEN
        RAISE EXCEPTION 'Expected CUST-003 email to be empty string, not NULL';
    END IF;
    IF v_phone <> '' THEN
        RAISE EXCEPTION 'Expected CUST-003 email to be empty string, got %', v_phone;
    END IF;
    RAISE NOTICE 'PASS empty-string seed semantics (PG keeps '''')';

    -- 4) category tree depth
    SELECT MAX(depth) INTO v_depth FROM category_tree(NULL);
    IF v_depth <> 2 THEN
        RAISE EXCEPTION 'category_tree depth expected 2, got %', v_depth;
    END IF;
    IF NOT is_descendant(2, 1) THEN
        RAISE EXCEPTION 'Phones should be descendant of Electronics';
    END IF;
    IF is_descendant(5, 1) THEN
        RAISE EXCEPTION 'Kitchen should not be descendant of Electronics';
    END IF;
    RAISE NOTICE 'PASS category_tree / is_descendant';

    -- 5) place_order happy path
    SELECT o.order_id, o.order_total
      INTO v_order_id, v_order_total
      FROM place_order(1000, 5001, 1, NULL) AS o;

    IF v_order_id IS NULL OR v_order_total <> line_total(8999.9900, 1, 0.1500) THEN
        RAISE EXCEPTION 'place_order failed: id=% total=%', v_order_id, v_order_total;
    END IF;
    RAISE NOTICE 'PASS place_order id=% total=%', v_order_id, v_order_total;

    -- 6) cancel restores reserved qty path
    PERFORM cancel_order(v_order_id);
    IF (SELECT order_status FROM orders WHERE order_id = v_order_id) <> 'CANCELLED' THEN
        RAISE EXCEPTION 'cancel_order did not set CANCELLED';
    END IF;
    RAISE NOTICE 'PASS cancel_order';

    -- 7) insufficient stock raises; in-function audit rolls back with the error
    --    (Oracle AUTONOMOUS_TRANSACTION would keep it — see articles/02)
    SELECT COUNT(*) INTO v_audit_before FROM audit_log WHERE event_type = 'ORDER_REJECTED';
    BEGIN
        PERFORM place_order(1000, 5002, 9999, 'should fail');
        RAISE EXCEPTION 'expected insufficient stock error';
    EXCEPTION
        WHEN check_violation THEN
            NULL;
    END;
    SELECT COUNT(*) INTO v_audit_after FROM audit_log WHERE event_type = 'ORDER_REJECTED';
    IF v_audit_after <> v_audit_before THEN
        RAISE EXCEPTION 'expected ORDER_REJECTED audit to roll back with the failed call';
    END IF;
    RAISE NOTICE 'PASS stock rejection (audit rolled back — autonomy trap demonstrated)';

    RAISE NOTICE 'ALL PARITY CHECKS PASSED';
END;
$$;
