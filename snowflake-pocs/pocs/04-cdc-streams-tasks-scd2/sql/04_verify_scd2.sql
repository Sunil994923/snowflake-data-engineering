-- =============================================================================
-- POC 04 · Step 4 — Verify the SCD Type 2 history
-- =============================================================================
USE ROLE SNOWMART_ENGINEER;
USE WAREHOUSE SNOWMART_TRANSFORM_WH;
USE SCHEMA SNOWMART.STAGING;

-- Overall shape
SELECT COUNT(*)                                    AS total_versions,   -- 206
       COUNT_IF(is_current)                        AS current_rows,     -- 200
       COUNT_IF(NOT is_current)                    AS history_rows,     -- 6
       COUNT_IF(is_deleted)                        AS deleted_rows      -- 1
FROM DIM_CUSTOMER_SCD2;

-- Full history of the customers we changed
SELECT customer_id, loyalty_tier, city, region, valid_from, valid_to, is_current, is_deleted
FROM DIM_CUSTOMER_SCD2
WHERE customer_id IN (1, 2, 3, 10, 200, 201)
ORDER BY customer_id, valid_from;

-- Data-quality rules every SCD2 table must satisfy (each should return 0)
SELECT 'more than one current version' AS rule, COUNT(*) AS violations
FROM (SELECT customer_id FROM DIM_CUSTOMER_SCD2 WHERE is_current GROUP BY 1 HAVING COUNT(*) > 1)
UNION ALL
SELECT 'current version with valid_to set', COUNT(*) FROM DIM_CUSTOMER_SCD2 WHERE is_current AND valid_to IS NOT NULL
UNION ALL
SELECT 'history version without valid_to', COUNT(*) FROM DIM_CUSTOMER_SCD2 WHERE NOT is_current AND valid_to IS NULL;

-- "As-of" query: what tier did customer 2 have at a point in time?
SELECT customer_id, loyalty_tier
FROM DIM_CUSTOMER_SCD2
WHERE customer_id = 2
  AND valid_from <= CURRENT_TIMESTAMP()
  AND (valid_to > CURRENT_TIMESTAMP() OR valid_to IS NULL);

-- The child task wrote one log row per graph run
SELECT * FROM SCD2_RUN_LOG ORDER BY run_at;

-- IMPORTANT: suspend the root task when you're done so it stops checking every minute.
ALTER TASK TASK_APPLY_CUSTOMER_CDC SUSPEND;
