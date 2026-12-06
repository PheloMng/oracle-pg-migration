-- =============================================================================
-- Acme Retail — Oracle source schema
-- Demonstrates patterns that commonly break during Oracle → PostgreSQL moves.
-- =============================================================================

ALTER SESSION SET NLS_LENGTH_SEMANTICS = CHAR;

CREATE TABLE customers (
    customer_id     NUMBER(10)      PRIMARY KEY,
    customer_code   VARCHAR2(32)    NOT NULL,
    full_name       VARCHAR2(200)   NOT NULL,
    email           VARCHAR2(200),
    phone           VARCHAR2(40),
    status          VARCHAR2(20)    DEFAULT 'ACTIVE' NOT NULL,
    created_at      TIMESTAMP       DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT uq_customers_code UNIQUE (customer_code)
);

CREATE TABLE product_categories (
    category_id     NUMBER(10)      PRIMARY KEY,
    parent_id       NUMBER(10),
    category_name   VARCHAR2(100)   NOT NULL,
    CONSTRAINT fk_cat_parent FOREIGN KEY (parent_id)
        REFERENCES product_categories (category_id)
);

CREATE TABLE products (
    product_id      NUMBER(10)      PRIMARY KEY,
    sku             VARCHAR2(40)    NOT NULL,
    category_id     NUMBER(10)      NOT NULL,
    product_name    VARCHAR2(200)   NOT NULL,
    unit_price      NUMBER(12, 4)   NOT NULL,
    tax_rate        NUMBER(5, 4)    DEFAULT 0.15 NOT NULL,
    is_active       CHAR(1)         DEFAULT 'Y' NOT NULL,
    CONSTRAINT uq_products_sku UNIQUE (sku),
    CONSTRAINT fk_products_cat FOREIGN KEY (category_id)
        REFERENCES product_categories (category_id),
    CONSTRAINT ck_products_active CHECK (is_active IN ('Y', 'N'))
);

CREATE TABLE inventory (
    product_id      NUMBER(10)      PRIMARY KEY,
    qty_on_hand     NUMBER(12)      DEFAULT 0 NOT NULL,
    qty_reserved    NUMBER(12)      DEFAULT 0 NOT NULL,
    CONSTRAINT fk_inventory_product FOREIGN KEY (product_id)
        REFERENCES products (product_id)
);

CREATE TABLE orders (
    order_id        NUMBER(10)      PRIMARY KEY,
    customer_id     NUMBER(10)      NOT NULL,
    order_status    VARCHAR2(20)    DEFAULT 'NEW' NOT NULL,
    order_total     NUMBER(14, 4)   DEFAULT 0 NOT NULL,
    notes           VARCHAR2(4000),
    created_at      TIMESTAMP       DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT fk_orders_customer FOREIGN KEY (customer_id)
        REFERENCES customers (customer_id)
);

CREATE TABLE order_lines (
    order_line_id   NUMBER(10)      PRIMARY KEY,
    order_id        NUMBER(10)      NOT NULL,
    product_id      NUMBER(10)      NOT NULL,
    qty             NUMBER(12)      NOT NULL,
    unit_price      NUMBER(12, 4)   NOT NULL,
    line_total      NUMBER(14, 4)   NOT NULL,
    CONSTRAINT fk_lines_order FOREIGN KEY (order_id)
        REFERENCES orders (order_id),
    CONSTRAINT fk_lines_product FOREIGN KEY (product_id)
        REFERENCES products (product_id)
);

CREATE TABLE audit_log (
    audit_id        NUMBER(12)      PRIMARY KEY,
    event_type      VARCHAR2(40)    NOT NULL,
    entity_name     VARCHAR2(60)    NOT NULL,
    entity_id       NUMBER(12),
    message         VARCHAR2(4000),
    created_at      TIMESTAMP       DEFAULT SYSTIMESTAMP NOT NULL
);

CREATE SEQUENCE seq_customers     START WITH 1000 INCREMENT BY 1;
CREATE SEQUENCE seq_categories    START WITH 100  INCREMENT BY 1;
CREATE SEQUENCE seq_products      START WITH 5000 INCREMENT BY 1;
CREATE SEQUENCE seq_orders        START WITH 10000 INCREMENT BY 1;
CREATE SEQUENCE seq_order_lines   START WITH 50000 INCREMENT BY 1;
CREATE SEQUENCE seq_audit         START WITH 1 INCREMENT BY 1;
