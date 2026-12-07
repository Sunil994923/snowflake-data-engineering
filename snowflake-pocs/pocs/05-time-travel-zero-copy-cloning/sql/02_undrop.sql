-- =============================================================================
-- POC 05 · Step 2 — UNDROP a table (and see why names matter)
-- =============================================================================
USE ROLE SNOWMART_ENGINEER;
USE WAREHOUSE SNOWMART_TRANSFORM_WH;
USE SCHEMA SNOWMART.RAW;

DROP TABLE ORDERS_TT_LAB;
SELECT COUNT(*) FROM ORDERS_TT_LAB;          -- error: does not exist or not authorized

-- Dropped tables stay recoverable for the retention period
SHOW TABLES HISTORY LIKE 'ORDERS_TT_LAB' IN SCHEMA SNOWMART.RAW;   -- dropped_on is populated

UNDROP TABLE ORDERS_TT_LAB;
SELECT COUNT(*) AS orders FROM ORDERS_TT_LAB; -- 2035

-- Gotcha: if a NEW table with the same name exists, UNDROP fails.
-- Rename the new one first:  ALTER TABLE ORDERS_TT_LAB RENAME TO ORDERS_TT_LAB_NEW;

DROP TABLE ORDERS_TT_LAB;                    -- clean up
