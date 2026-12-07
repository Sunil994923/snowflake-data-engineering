-- =============================================================================
-- POC 04 · Step 3 — Simulate CRM changes and watch the pipeline apply them
-- =============================================================================
USE ROLE SNOWMART_ENGINEER;
USE WAREHOUSE SNOWMART_TRANSFORM_WH;
USE SCHEMA SNOWMART.RAW;

-- ---------------- Batch 1 ----------------
UPDATE CRM_CUSTOMERS SET loyalty_tier = 'GOLD'   WHERE customer_id = 1;      -- SILVER -> GOLD
UPDATE CRM_CUSTOMERS SET loyalty_tier = 'SILVER' WHERE customer_id IN (2, 3); -- BRONZE -> SILVER
UPDATE CRM_CUSTOMERS SET city = 'Mumbai', region = 'WEST' WHERE customer_id = 10;  -- moved from Hyderabad/SOUTH
INSERT INTO CRM_CUSTOMERS (customer_id, first_name, last_name, email, phone, city, region, signup_date, loyalty_tier)
VALUES (201, 'Sunil', 'Kumar', 'sunil.kumar201@example.com', '+91-9000000201', 'Hyderabad', 'SOUTH',
        '2026-07-01', 'BRONZE');
DELETE FROM CRM_CUSTOMERS WHERE customer_id = 200;

-- What did the stream capture? (Reading in a plain SELECT does NOT consume it.)
SELECT customer_id, loyalty_tier, city, METADATA$ACTION, METADATA$ISUPDATE
FROM CRM_CUSTOMERS_STREAM
ORDER BY customer_id, METADATA$ACTION;
-- 10 rows: 4 updates x 2 (DELETE + INSERT, ISUPDATE = TRUE), 1 INSERT (201), 1 DELETE (200)

-- Run the graph now instead of waiting for the schedule:
EXECUTE TASK SNOWMART.STAGING.TASK_APPLY_CUSTOMER_CDC;

-- Wait about 30-60 seconds, then check the run:
SELECT name, state, scheduled_time, completed_time, error_message
FROM TABLE(SNOWMART.INFORMATION_SCHEMA.TASK_HISTORY(
        SCHEDULED_TIME_RANGE_START => DATEADD(MINUTE, -15, CURRENT_TIMESTAMP())))
ORDER BY scheduled_time DESC;

SELECT SYSTEM$STREAM_HAS_DATA('CRM_CUSTOMERS_STREAM') AS has_data;    -- FALSE: consumed by the MERGE

-- ---------------- Batch 2 ----------------
UPDATE CRM_CUSTOMERS SET loyalty_tier = 'GOLD' WHERE customer_id = 2;   -- second change for the same customer
EXECUTE TASK SNOWMART.STAGING.TASK_APPLY_CUSTOMER_CDC;
-- wait ~30-60 seconds before running 04_verify_scd2.sql
