-- =============================================================================
-- Converted routines (Oracle packages → PostgreSQL schema-scoped functions)
-- =============================================================================

SET search_path TO retail, public;

-- -----------------------------------------------------------------------------
-- pkg_util → retail.util_*
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION util_coalesce_blank(p_value TEXT, p_fallback TEXT)
RETURNS TEXT
LANGUAGE sql
IMMUTABLE
AS $$
    -- Oracle: '' IS NULL. PostgreSQL: '' IS DISTINCT FROM NULL.
    -- nullif restores Oracle-like blank handling at the boundary.
    SELECT COALESCE(NULLIF(BTRIM(p_value), ''), p_fallback);
$$;

CREATE OR REPLACE FUNCTION util_format_money(p_amount NUMERIC)
RETURNS TEXT
LANGUAGE sql
IMMUTABLE
AS $$
    SELECT TO_CHAR(p_amount, 'FM999,999,990.00');
$$;

CREATE OR REPLACE FUNCTION util_emit_debug(p_message TEXT)
RETURNS VOID
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE NOTICE '% | %', TO_CHAR(CLOCK_TIMESTAMP(), 'YYYY-MM-DD HH24:MI:SS.MS'), p_message;
END;
$$;

-- -----------------------------------------------------------------------------
-- pkg_audit → retail.audit_log_event
-- True AUTONOMOUS_TRANSACTION needs a second session (dblink / app code).
-- Default path writes in the caller transaction; autonomous helper uses dblink.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION audit_log_event(
    p_event_type  TEXT,
    p_entity_name TEXT,
    p_entity_id   BIGINT,
    p_message     TEXT
) RETURNS BIGINT
LANGUAGE plpgsql
AS $$
DECLARE
    v_id BIGINT;
BEGIN
    INSERT INTO audit_log (event_type, entity_name, entity_id, message)
    VALUES (p_event_type, p_entity_name, p_entity_id, p_message)
    RETURNING audit_id INTO v_id;
    RETURN v_id;
END;
$$;

CREATE OR REPLACE FUNCTION audit_log_event_autonomous(
    p_event_type  TEXT,
    p_entity_name TEXT,
    p_entity_id   BIGINT,
    p_message     TEXT
) RETURNS BIGINT
LANGUAGE plpgsql
AS $$
DECLARE
    v_id BIGINT;
    v_conn TEXT := 'autonomous_audit';
BEGIN
    -- Requires: CREATE EXTENSION dblink; and a loopback connection string.
    -- Used only when you need the Oracle AUTONOMOUS_TRANSACTION behaviour
    -- (audit survives a later ROLLBACK in the caller).
    IF NOT EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'dblink') THEN
        RAISE EXCEPTION 'dblink extension required for autonomous audit'
            USING HINT = 'Run: CREATE EXTENSION dblink; or call audit_log_event instead';
    END IF;

    PERFORM dblink_connect_u(
        v_conn,
        format(
            'dbname=%s user=%s',
            current_database(),
            current_user
        )
    );

    SELECT audit_id INTO v_id
    FROM dblink(
        v_conn,
        format(
            $sql$
            INSERT INTO retail.audit_log (event_type, entity_name, entity_id, message)
            VALUES (%L, %L, %s, %L)
            RETURNING audit_id
            $sql$,
            p_event_type,
            p_entity_name,
            COALESCE(p_entity_id::TEXT, 'NULL'),
            p_message
        )
    ) AS t(audit_id BIGINT);

    PERFORM dblink_disconnect(v_conn);
    RETURN v_id;
EXCEPTION
    WHEN OTHERS THEN
        BEGIN
            PERFORM dblink_disconnect(v_conn);
        EXCEPTION WHEN OTHERS THEN
            NULL;
        END;
        RAISE;
END;
$$;

-- -----------------------------------------------------------------------------
-- pkg_catalog → recursive CTEs (CONNECT BY replacement)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION category_tree(p_root_id BIGINT DEFAULT NULL)
RETURNS TABLE (
    category_id   BIGINT,
    category_name VARCHAR,
    depth         INT,
    path          TEXT
)
LANGUAGE sql
STABLE
AS $$
    WITH RECURSIVE tree AS (
        SELECT
            c.category_id,
            c.category_name,
            1 AS depth,
            (' > ' || c.category_name) AS path
        FROM product_categories c
        WHERE (p_root_id IS NULL AND c.parent_id IS NULL)
           OR c.category_id = p_root_id

        UNION ALL

        SELECT
            c.category_id,
            c.category_name,
            t.depth + 1,
            t.path || ' > ' || c.category_name
        FROM product_categories c
        JOIN tree t ON c.parent_id = t.category_id
    )
    SELECT tree.category_id, tree.category_name, tree.depth, tree.path
    FROM tree
    ORDER BY path;
$$;

CREATE OR REPLACE FUNCTION is_descendant(p_category_id BIGINT, p_ancestor_id BIGINT)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
AS $$
    WITH RECURSIVE walk AS (
        SELECT category_id, parent_id
        FROM product_categories
        WHERE category_id = p_ancestor_id

        UNION ALL

        SELECT c.category_id, c.parent_id
        FROM product_categories c
        JOIN walk w ON c.parent_id = w.category_id
    )
    SELECT EXISTS (
        SELECT 1 FROM walk WHERE category_id = p_category_id
    );
$$;

-- -----------------------------------------------------------------------------
-- pkg_orders → place_order / cancel_order / line_total
-- OUT parameters become RETURNS TABLE / composite result.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION line_total(
    p_unit_price NUMERIC,
    p_qty        NUMERIC,
    p_tax_rate   NUMERIC
) RETURNS NUMERIC
LANGUAGE sql
IMMUTABLE
AS $$
    SELECT ROUND((p_unit_price * p_qty) + (p_unit_price * p_qty * p_tax_rate), 4);
$$;

CREATE OR REPLACE FUNCTION place_order(
    p_customer_id BIGINT,
    p_product_id  BIGINT,
    p_qty         BIGINT,
    p_notes       TEXT DEFAULT NULL
) RETURNS TABLE (order_id BIGINT, order_total NUMERIC)
LANGUAGE plpgsql
AS $$
DECLARE
    v_price      NUMERIC(12, 4);
    v_tax_rate   NUMERIC(5, 4);
    v_on_hand    BIGINT;
    v_reserved   BIGINT;
    v_order_id   BIGINT;
    v_total      NUMERIC(14, 4);
    v_line_id    BIGINT;
    v_notes      TEXT;
BEGIN
    IF p_qty IS NULL OR p_qty <= 0 THEN
        RAISE EXCEPTION 'Quantity must be positive' USING ERRCODE = 'check_violation';
    END IF;

    SELECT unit_price, tax_rate
      INTO v_price, v_tax_rate
      FROM products
     WHERE product_id = p_product_id
       AND is_active
     FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Product % not found or inactive', p_product_id;
    END IF;

    SELECT qty_on_hand, qty_reserved
      INTO v_on_hand, v_reserved
      FROM inventory
     WHERE product_id = p_product_id
     FOR UPDATE;

    IF (v_on_hand - v_reserved) < p_qty THEN
        PERFORM audit_log_event(
            'ORDER_REJECTED', 'PRODUCTS', p_product_id,
            'Insufficient stock for qty=' || p_qty
        );
        RAISE EXCEPTION 'Insufficient stock' USING ERRCODE = 'check_violation';
    END IF;

    v_order_id := NEXTVAL('seq_orders');
    v_total := line_total(v_price, p_qty, v_tax_rate);
    v_notes := util_coalesce_blank(p_notes, 'No notes');

    INSERT INTO orders (order_id, customer_id, order_status, order_total, notes)
    VALUES (v_order_id, p_customer_id, 'NEW', v_total, v_notes);

    v_line_id := NEXTVAL('seq_order_lines');
    INSERT INTO order_lines (
        order_line_id, order_id, product_id, qty, unit_price, line_total
    ) VALUES (
        v_line_id, v_order_id, p_product_id, p_qty, v_price, v_total
    );

    UPDATE inventory
       SET qty_reserved = qty_reserved + p_qty
     WHERE product_id = p_product_id;

    PERFORM audit_log_event(
        'ORDER_PLACED', 'ORDERS', v_order_id,
        'total=' || util_format_money(v_total)
    );
    PERFORM util_emit_debug('place_order completed order_id=' || v_order_id);

    order_id := v_order_id;
    order_total := v_total;
    RETURN NEXT;
EXCEPTION
    WHEN OTHERS THEN
        PERFORM audit_log_event(
            'ORDER_ERROR', 'ORDERS', v_order_id,
            SQLERRM
        );
        RAISE;
END;
$$;

CREATE OR REPLACE FUNCTION cancel_order(p_order_id BIGINT)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
    v_status TEXT;
BEGIN
    SELECT order_status
      INTO v_status
      FROM orders
     WHERE order_id = p_order_id
     FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Order % not found', p_order_id;
    END IF;

    IF v_status = 'CANCELLED' THEN
        RETURN;
    END IF;

    UPDATE inventory i
       SET qty_reserved = i.qty_reserved - l.qty
      FROM order_lines l
     WHERE l.order_id = p_order_id
       AND i.product_id = l.product_id;

    UPDATE orders
       SET order_status = 'CANCELLED'
     WHERE order_id = p_order_id;

    PERFORM audit_log_event('ORDER_CANCELLED', 'ORDERS', p_order_id, NULL);
END;
$$;
