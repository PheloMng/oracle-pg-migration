-- =============================================================================
-- Acme Retail — PostgreSQL / Aurora PostgreSQL target schema
-- Converted from oracle/retail/01_schema.sql
-- =============================================================================

CREATE SCHEMA IF NOT EXISTS retail;
SET search_path TO retail, public;

CREATE TABLE customers (
    customer_id     BIGINT          PRIMARY KEY,
    customer_code   VARCHAR(32)     NOT NULL,
    full_name       VARCHAR(200)    NOT NULL,
    email           VARCHAR(200),
    phone           VARCHAR(40),
    status          VARCHAR(20)     NOT NULL DEFAULT 'ACTIVE',
    created_at      TIMESTAMPTZ     NOT NULL DEFAULT CLOCK_TIMESTAMP(),
    CONSTRAINT uq_customers_code UNIQUE (customer_code)
);

CREATE TABLE product_categories (
    category_id     BIGINT          PRIMARY KEY,
    parent_id       BIGINT          REFERENCES product_categories (category_id),
    category_name   VARCHAR(100)    NOT NULL
);

CREATE TABLE products (
    product_id      BIGINT          PRIMARY KEY,
    sku             VARCHAR(40)     NOT NULL,
    category_id     BIGINT          NOT NULL REFERENCES product_categories (category_id),
    product_name    VARCHAR(200)    NOT NULL,
    unit_price      NUMERIC(12, 4)  NOT NULL,
    tax_rate        NUMERIC(5, 4)   NOT NULL DEFAULT 0.15,
    is_active       BOOLEAN         NOT NULL DEFAULT TRUE,
    CONSTRAINT uq_products_sku UNIQUE (sku)
);

CREATE TABLE inventory (
    product_id      BIGINT          PRIMARY KEY REFERENCES products (product_id),
    qty_on_hand     BIGINT          NOT NULL DEFAULT 0,
    qty_reserved    BIGINT          NOT NULL DEFAULT 0
);

CREATE TABLE orders (
    order_id        BIGINT          PRIMARY KEY,
    customer_id     BIGINT          NOT NULL REFERENCES customers (customer_id),
    order_status    VARCHAR(20)     NOT NULL DEFAULT 'NEW',
    order_total     NUMERIC(14, 4)  NOT NULL DEFAULT 0,
    notes           TEXT,
    created_at      TIMESTAMPTZ     NOT NULL DEFAULT CLOCK_TIMESTAMP()
);

CREATE TABLE order_lines (
    order_line_id   BIGINT          PRIMARY KEY,
    order_id        BIGINT          NOT NULL REFERENCES orders (order_id),
    product_id      BIGINT          NOT NULL REFERENCES products (product_id),
    qty             BIGINT          NOT NULL,
    unit_price      NUMERIC(12, 4)  NOT NULL,
    line_total      NUMERIC(14, 4)  NOT NULL
);

CREATE TABLE audit_log (
    audit_id        BIGSERIAL       PRIMARY KEY,
    event_type      VARCHAR(40)     NOT NULL,
    entity_name     VARCHAR(60)     NOT NULL,
    entity_id       BIGINT,
    message         TEXT,
    created_at      TIMESTAMPTZ     NOT NULL DEFAULT CLOCK_TIMESTAMP()
);

CREATE SEQUENCE seq_customers   START WITH 1000 INCREMENT BY 1;
CREATE SEQUENCE seq_categories  START WITH 100  INCREMENT BY 1;
CREATE SEQUENCE seq_products    START WITH 5000 INCREMENT BY 1;
CREATE SEQUENCE seq_orders      START WITH 10000 INCREMENT BY 1;
CREATE SEQUENCE seq_order_lines START WITH 50000 INCREMENT BY 1;

-- Replication / CDC helper: keep a watermark for cutover validation
CREATE TABLE migration_watermarks (
    source_system   TEXT PRIMARY KEY,
    last_scn_or_lsn TEXT,
    last_event_at   TIMESTAMPTZ,
    notes           TEXT
);
