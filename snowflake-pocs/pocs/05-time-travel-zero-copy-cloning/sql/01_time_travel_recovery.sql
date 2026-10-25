-- =============================================================================
-- POC 05 · Step 1 — Recover from an accidental UPDATE with Time Travel
-- Works on a clone of RAW.ORDERS so the real table is never at risk.
-- =============================================================================
USE ROLE SNOWMART_ENGINEER;
USE WAREHOUSE SNOWMART_TRANSFORM_WH;
USE SCHEMA SNOWMART.RAW;

CREATE OR REPLACE TABLE ORDERS_TT_LAB CLONE ORDERS;

-- How long can we travel back? (inherited from the database: 1 day; up to 90 on Enterprise)
SHOW PARAMETERS LIKE 'DATA_RETENTION_TIME_IN_DAYS' IN TABLE ORDERS_TT_LAB;

-- Baseline
SELECT status, COUNT(*) AS orders FROM ORDERS_TT_LAB GROUP BY 1 ORDER BY 2 DESC;

-- ⚠️ The "mistake": an UPDATE without a WHERE clause
UPDATE ORDERS_TT_LAB SET status = 'CANCELLED';
SET bad_query_id = LAST_QUERY_ID();          -- remember which statement did the damage

SELECT status, COUNT(*) AS orders FROM ORDERS_TT_LAB GROUP BY 1;   -- CANCELLED 2035  😱

-- Look at the table as it was just BEFORE the bad statement
SELECT status, COUNT(*) AS orders
FROM ORDERS_TT_LAB BEFORE (STATEMENT => $bad_query_id)
GROUP BY 1 ORDER BY 2 DESC;

-- Other ways to address the past:
--   AT (OFFSET => -60*5)                         -> 5 minutes ago
--   AT (TIMESTAMP => '2026-10-25 10:00:00'::TIMESTAMP_LTZ)

-- Restore: clone the pre-mistake version, then atomically swap it in
CREATE OR REPLACE TABLE ORDERS_TT_LAB_RESTORED CLONE ORDERS_TT_LAB BEFORE (STATEMENT => $bad_query_id);
ALTER TABLE ORDERS_TT_LAB SWAP WITH ORDERS_TT_LAB_RESTORED;
DROP TABLE ORDERS_TT_LAB_RESTORED;           -- this now holds the damaged data

SELECT status, COUNT(*) AS orders FROM ORDERS_TT_LAB GROUP BY 1 ORDER BY 2 DESC;  -- back to baseline
