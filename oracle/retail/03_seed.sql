-- Seed data for Acme Retail (Oracle)

INSERT INTO customers (customer_id, customer_code, full_name, email, phone, status)
VALUES (seq_customers.NEXTVAL, 'CUST-001', 'Thabo Molefe', 'thabo@example.com', '+27821234567', 'ACTIVE');

INSERT INTO customers (customer_id, customer_code, full_name, email, phone, status)
VALUES (seq_customers.NEXTVAL, 'CUST-002', 'Aisha Khan', 'aisha@example.com', NULL, 'ACTIVE');

INSERT INTO customers (customer_id, customer_code, full_name, email, phone, status)
VALUES (seq_customers.NEXTVAL, 'CUST-003', 'Johan van Wyk', '', '+27829876543', 'ACTIVE');

-- Category tree: Electronics > Phones / Laptops ; Home > Kitchen
INSERT INTO product_categories (category_id, parent_id, category_name)
VALUES (1, NULL, 'Electronics');

INSERT INTO product_categories (category_id, parent_id, category_name)
VALUES (2, 1, 'Phones');

INSERT INTO product_categories (category_id, parent_id, category_name)
VALUES (3, 1, 'Laptops');

INSERT INTO product_categories (category_id, parent_id, category_name)
VALUES (4, NULL, 'Home');

INSERT INTO product_categories (category_id, parent_id, category_name)
VALUES (5, 4, 'Kitchen');

INSERT INTO products (product_id, sku, category_id, product_name, unit_price, tax_rate, is_active)
VALUES (5001, 'PHONE-X1', 2, 'Nova Phone X1', 8999.9900, 0.1500, 'Y');

INSERT INTO products (product_id, sku, category_id, product_name, unit_price, tax_rate, is_active)
VALUES (5002, 'LAP-PRO14', 3, 'ProBook 14', 18499.5000, 0.1500, 'Y');

INSERT INTO products (product_id, sku, category_id, product_name, unit_price, tax_rate, is_active)
VALUES (5003, 'KET-STEEL', 5, 'Steel Kettle', 649.9900, 0.1500, 'Y');

INSERT INTO inventory (product_id, qty_on_hand, qty_reserved) VALUES (5001, 40, 0);
INSERT INTO inventory (product_id, qty_on_hand, qty_reserved) VALUES (5002, 15, 2);
INSERT INTO inventory (product_id, qty_on_hand, qty_reserved) VALUES (5003, 120, 0);

COMMIT;
