-- =============================================================================
-- POC 02 · Step 6 — Reconcile the load against the expected results
-- Every number must match the README's "Expected output" tables exactly.
-- =============================================================================
USE ROLE SNOWMART_ENGINEER;
USE WAREHOUSE SNOWMART_LOAD_WH;
USE SCHEMA SNOWMART.RAW;

-- Rows per source file (traceability via the _source_file audit column)
SELECT SPLIT_PART(_source_file, '/', -1) AS source_file, COUNT(*) AS rows_loaded
FROM ORDERS
GROUP BY 1
ORDER BY 1;

-- Orders and gross amount by status
SELECT status, COUNT(*) AS orders, SUM(quantity * unit_price) AS gross_amount
FROM ORDERS
GROUP BY status
ORDER BY orders DESC;

-- Monthly revenue (completed + shipped)
SELECT TO_CHAR(order_ts, 'YYYY-MM') AS order_month, COUNT(*) AS orders,
       SUM(quantity * unit_price) AS revenue
FROM ORDERS
WHERE status IN ('COMPLETED', 'SHIPPED')
GROUP BY 1
ORDER BY 1;

-- Data-quality checks: each should return 0
SELECT 'duplicate order_id' AS check_name, COUNT(*) - COUNT(DISTINCT order_id) AS failures FROM ORDERS
UNION ALL SELECT 'null order_ts', COUNT_IF(order_ts IS NULL) FROM ORDERS
UNION ALL SELECT 'orphan customer_id', COUNT(*) FROM ORDERS o
          WHERE NOT EXISTS (SELECT 1 FROM CUSTOMERS c WHERE c.customer_id = o.customer_id)
UNION ALL SELECT 'orphan product_id', COUNT(*) FROM ORDERS o
          WHERE NOT EXISTS (SELECT 1 FROM PRODUCTS p WHERE p.product_id = o.product_id);
