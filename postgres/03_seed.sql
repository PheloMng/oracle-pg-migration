-- Seed data for Acme Retail (PostgreSQL)

SET search_path TO retail, public;

INSERT INTO customers (customer_id, customer_code, full_name, email, phone, status)
VALUES
    (NEXTVAL('seq_customers'), 'CUST-001', 'Thabo Molefe', 'thabo@example.com', '+27821234567', 'ACTIVE'),
    (NEXTVAL('seq_customers'), 'CUST-002', 'Aisha Khan', 'aisha@example.com', NULL, 'ACTIVE'),
    -- Intentionally empty string phone — behaves differently than Oracle ''
    (NEXTVAL('seq_customers'), 'CUST-003', 'Johan van Wyk', '', '+27829876543', 'ACTIVE');

INSERT INTO product_categories (category_id, parent_id, category_name) VALUES
    (1, NULL, 'Electronics'),
    (2, 1, 'Phones'),
    (3, 1, 'Laptops'),
    (4, NULL, 'Home'),
    (5, 4, 'Kitchen');

INSERT INTO products (product_id, sku, category_id, product_name, unit_price, tax_rate, is_active)
VALUES
    (5001, 'PHONE-X1', 2, 'Nova Phone X1', 8999.9900, 0.1500, TRUE),
    (5002, 'LAP-PRO14', 3, 'ProBook 14', 18499.5000, 0.1500, TRUE),
    (5003, 'KET-STEEL', 5, 'Steel Kettle', 649.9900, 0.1500, TRUE);

INSERT INTO inventory (product_id, qty_on_hand, qty_reserved) VALUES
    (5001, 40, 0),
    (5002, 15, 2),
    (5003, 120, 0);

INSERT INTO migration_watermarks (source_system, last_scn_or_lsn, last_event_at, notes)
VALUES ('oracle-xe', NULL, NULL, 'Set during CDC cutover rehearsal');
