-- =============================================================================
-- PL/SQL packages showcasing common Oracle → PostgreSQL conversion traps
-- =============================================================================

-- -----------------------------------------------------------------------------
-- PKG_AUDIT: autonomous transactions (trap #2)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE pkg_audit AS
    PROCEDURE log_event(
        p_event_type  IN VARCHAR2,
        p_entity_name IN VARCHAR2,
        p_entity_id   IN NUMBER,
        p_message     IN VARCHAR2
    );
END pkg_audit;
/

CREATE OR REPLACE PACKAGE BODY pkg_audit AS
    PROCEDURE log_event(
        p_event_type  IN VARCHAR2,
        p_entity_name IN VARCHAR2,
        p_entity_id   IN NUMBER,
        p_message     IN VARCHAR2
    ) IS
        PRAGMA AUTONOMOUS_TRANSACTION;
    BEGIN
        INSERT INTO audit_log (audit_id, event_type, entity_name, entity_id, message)
        VALUES (seq_audit.NEXTVAL, p_event_type, p_entity_name, p_entity_id, p_message);
        COMMIT;
    END log_event;
END pkg_audit;
/

-- -----------------------------------------------------------------------------
-- PKG_UTIL: empty string vs NULL + DBMS_* helpers (traps #4 and #6)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE pkg_util AS
    FUNCTION coalesce_blank(p_value IN VARCHAR2, p_fallback IN VARCHAR2)
        RETURN VARCHAR2;

    FUNCTION format_money(p_amount IN NUMBER)
        RETURN VARCHAR2;

    PROCEDURE emit_debug(p_message IN VARCHAR2);
END pkg_util;
/

CREATE OR REPLACE PACKAGE BODY pkg_util AS
    -- Oracle treats '' as NULL. Callers often rely on that.
    FUNCTION coalesce_blank(p_value IN VARCHAR2, p_fallback IN VARCHAR2)
        RETURN VARCHAR2
    IS
    BEGIN
        IF p_value IS NULL OR p_value = '' THEN
            RETURN p_fallback;
        END IF;
        RETURN p_value;
    END coalesce_blank;

    FUNCTION format_money(p_amount IN NUMBER)
        RETURN VARCHAR2
    IS
    BEGIN
        RETURN TO_CHAR(p_amount, 'FM999G999G990D00');
    END format_money;

    PROCEDURE emit_debug(p_message IN VARCHAR2) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(
            TO_CHAR(SYSTIMESTAMP, 'YYYY-MM-DD HH24:MI:SS.FF3') || ' | ' || p_message
        );
    END emit_debug;
END pkg_util;
/

-- -----------------------------------------------------------------------------
-- PKG_CATALOG: hierarchical queries with CONNECT BY (trap #3)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE pkg_catalog AS
    TYPE t_category_path IS RECORD (
        category_id   NUMBER,
        category_name VARCHAR2(100),
        depth         NUMBER,
        path          VARCHAR2(4000)
    );
    TYPE t_category_path_tab IS TABLE OF t_category_path;

    FUNCTION category_tree(p_root_id IN NUMBER DEFAULT NULL)
        RETURN t_category_path_tab PIPELINED;

    FUNCTION is_descendant(p_category_id IN NUMBER, p_ancestor_id IN NUMBER)
        RETURN CHAR;
END pkg_catalog;
/

CREATE OR REPLACE PACKAGE BODY pkg_catalog AS
    FUNCTION category_tree(p_root_id IN NUMBER DEFAULT NULL)
        RETURN t_category_path_tab PIPELINED
    IS
    BEGIN
        FOR r IN (
            SELECT
                category_id,
                category_name,
                LEVEL AS depth,
                SYS_CONNECT_BY_PATH(category_name, ' > ') AS path
            FROM product_categories
            START WITH (p_root_id IS NULL AND parent_id IS NULL)
                    OR category_id = p_root_id
            CONNECT BY PRIOR category_id = parent_id
            ORDER SIBLINGS BY category_name
        ) LOOP
            PIPE ROW (t_category_path(
                r.category_id, r.category_name, r.depth, r.path
            ));
        END LOOP;
        RETURN;
    END category_tree;

    FUNCTION is_descendant(p_category_id IN NUMBER, p_ancestor_id IN NUMBER)
        RETURN CHAR
    IS
        v_found NUMBER := 0;
    BEGIN
        SELECT COUNT(*)
          INTO v_found
          FROM product_categories
         WHERE category_id = p_category_id
         START WITH category_id = p_ancestor_id
       CONNECT BY PRIOR category_id = parent_id;

        IF v_found > 0 THEN
            RETURN 'Y';
        END IF;
        RETURN 'N';
    END is_descendant;
END pkg_catalog;
/

-- -----------------------------------------------------------------------------
-- PKG_ORDERS: packages, OUT params, NUMBER quirks (traps #1 and #5)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE pkg_orders AS
    PROCEDURE place_order(
        p_customer_id  IN  NUMBER,
        p_product_id   IN  NUMBER,
        p_qty          IN  NUMBER,
        p_notes        IN  VARCHAR2 DEFAULT NULL,
        p_order_id     OUT NUMBER,
        p_order_total  OUT NUMBER
    );

    FUNCTION line_total(
        p_unit_price IN NUMBER,
        p_qty        IN NUMBER,
        p_tax_rate   IN NUMBER
    ) RETURN NUMBER;

    PROCEDURE cancel_order(p_order_id IN NUMBER);
END pkg_orders;
/

CREATE OR REPLACE PACKAGE BODY pkg_orders AS
    FUNCTION line_total(
        p_unit_price IN NUMBER,
        p_qty        IN NUMBER,
        p_tax_rate   IN NUMBER
    ) RETURN NUMBER
    IS
        -- NUMBER without scale can surprise you after migration
        v_subtotal NUMBER;
        v_tax      NUMBER;
    BEGIN
        v_subtotal := p_unit_price * p_qty;
        v_tax      := v_subtotal * p_tax_rate;
        RETURN ROUND(v_subtotal + v_tax, 4);
    END line_total;

    PROCEDURE place_order(
        p_customer_id  IN  NUMBER,
        p_product_id   IN  NUMBER,
        p_qty          IN  NUMBER,
        p_notes        IN  VARCHAR2 DEFAULT NULL,
        p_order_id     OUT NUMBER,
        p_order_total  OUT NUMBER
    ) IS
        v_price     products.unit_price%TYPE;
        v_tax_rate  products.tax_rate%TYPE;
        v_on_hand   inventory.qty_on_hand%TYPE;
        v_reserved  inventory.qty_reserved%TYPE;
        v_line_id   NUMBER;
        v_notes     VARCHAR2(4000);
    BEGIN
        IF p_qty IS NULL OR p_qty <= 0 THEN
            RAISE_APPLICATION_ERROR(-20001, 'Quantity must be positive');
        END IF;

        SELECT unit_price, tax_rate
          INTO v_price, v_tax_rate
          FROM products
         WHERE product_id = p_product_id
           AND is_active = 'Y'
           FOR UPDATE;

        SELECT qty_on_hand, qty_reserved
          INTO v_on_hand, v_reserved
          FROM inventory
         WHERE product_id = p_product_id
           FOR UPDATE;

        IF (v_on_hand - v_reserved) < p_qty THEN
            pkg_audit.log_event(
                'ORDER_REJECTED', 'PRODUCTS', p_product_id,
                'Insufficient stock for qty=' || p_qty
            );
            RAISE_APPLICATION_ERROR(-20002, 'Insufficient stock');
        END IF;

        p_order_id := seq_orders.NEXTVAL;
        p_order_total := line_total(v_price, p_qty, v_tax_rate);
        v_notes := pkg_util.coalesce_blank(p_notes, 'No notes');

        INSERT INTO orders (order_id, customer_id, order_status, order_total, notes)
        VALUES (p_order_id, p_customer_id, 'NEW', p_order_total, v_notes);

        v_line_id := seq_order_lines.NEXTVAL;
        INSERT INTO order_lines (
            order_line_id, order_id, product_id, qty, unit_price, line_total
        ) VALUES (
            v_line_id, p_order_id, p_product_id, p_qty, v_price, p_order_total
        );

        UPDATE inventory
           SET qty_reserved = qty_reserved + p_qty
         WHERE product_id = p_product_id;

        pkg_audit.log_event(
            'ORDER_PLACED', 'ORDERS', p_order_id,
            'total=' || pkg_util.format_money(p_order_total)
        );

        pkg_util.emit_debug('place_order completed order_id=' || p_order_id);
    EXCEPTION
        WHEN OTHERS THEN
            pkg_audit.log_event(
                'ORDER_ERROR', 'ORDERS', p_order_id,
                SQLERRM
            );
            RAISE;
    END place_order;

    PROCEDURE cancel_order(p_order_id IN NUMBER) IS
        v_status orders.order_status%TYPE;
    BEGIN
        SELECT order_status
          INTO v_status
          FROM orders
         WHERE order_id = p_order_id
           FOR UPDATE;

        IF v_status = 'CANCELLED' THEN
            RETURN;
        END IF;

        FOR r IN (
            SELECT product_id, qty FROM order_lines WHERE order_id = p_order_id
        ) LOOP
            UPDATE inventory
               SET qty_reserved = qty_reserved - r.qty
             WHERE product_id = r.product_id;
        END LOOP;

        UPDATE orders
           SET order_status = 'CANCELLED'
         WHERE order_id = p_order_id;

        pkg_audit.log_event('ORDER_CANCELLED', 'ORDERS', p_order_id, NULL);
    END cancel_order;
END pkg_orders;
/
