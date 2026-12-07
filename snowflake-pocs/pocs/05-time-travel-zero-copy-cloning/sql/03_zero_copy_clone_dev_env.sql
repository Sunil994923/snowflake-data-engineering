-- =============================================================================
-- POC 05 · Step 3 — A full dev environment in seconds with a zero-copy database clone
-- Run as: SNOWMART_ADMIN (needs CREATE DATABASE, granted in POC 01)
-- =============================================================================
USE ROLE SNOWMART_ADMIN;
USE WAREHOUSE SNOWMART_TRANSFORM_WH;

-- Clones every schema, table and view by copying METADATA only.
-- Storage is shared until one side changes data; only changed micro-partitions cost extra.
CREATE OR REPLACE DATABASE SNOWMART_DEV CLONE SNOWMART;

-- Same data, instantly
SELECT 'PROD' AS env, COUNT(*) AS orders FROM SNOWMART.RAW.ORDERS
UNION ALL
SELECT 'DEV',  COUNT(*) FROM SNOWMART_DEV.RAW.ORDERS;            -- 2035 / 2035

-- Developers experiment freely in DEV...
DELETE FROM SNOWMART_DEV.RAW.ORDERS WHERE status = 'CANCELLED';  -- 101 rows deleted
UPDATE SNOWMART_DEV.RAW.ORDERS SET channel = 'TEST' WHERE order_id < 100100;

-- ...and PROD is untouched
SELECT 'PROD' AS env, COUNT(*) AS orders, COUNT_IF(channel = 'TEST') AS test_rows FROM SNOWMART.RAW.ORDERS
UNION ALL
SELECT 'DEV',  COUNT(*), COUNT_IF(channel = 'TEST') FROM SNOWMART_DEV.RAW.ORDERS;
-- PROD 2035 / 0      DEV 1934 / 93  (99 orders < 100100, minus 6 that were CANCELLED and deleted)

-- Things a clone does NOT bring along (know these for interviews):
--   * files in internal named stages (the stage is cloned, its files are not)
--   * tasks are cloned SUSPENDED; pipes on internal stages are not cloned
--   * privileges on the source database itself (child objects keep their grants)
--   * views keep their SQL text: a view that says SNOWMART.RAW.X still reads PROD!
--     Use unqualified or schema-relative names in views that should follow the clone.

-- Clone a table as it was at a point in the past (Time Travel + cloning combined)
CREATE OR REPLACE TABLE SNOWMART_DEV.RAW.ORDERS_10_MIN_AGO
    CLONE SNOWMART.RAW.ORDERS AT (OFFSET => -60 * 10);   -- fails if the table is younger than 10 minutes

-- Clean up when finished (optional; also done in POC 01 cleanup)
-- DROP DATABASE SNOWMART_DEV;
