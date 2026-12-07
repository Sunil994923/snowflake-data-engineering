-- =============================================================================
-- POC 07 · Step 2 — Snowflake's three caches, observed
-- Run each query and note "Duration" in the results pane, then open the Query Profile.
-- =============================================================================
USE ROLE SNOWMART_ENGINEER;
USE WAREHOUSE SNOWMART_TRANSFORM_WH;
USE DATABASE SNOWMART;                                   -- INFORMATION_SCHEMA functions need a current database

-- Start cold: suspend the warehouse (clears its local disk cache) and disable the result cache.
ALTER WAREHOUSE SNOWMART_TRANSFORM_WH SUSPEND;          -- ignore the error if it's already suspended
ALTER SESSION SET USE_CACHED_RESULT = FALSE;

-- Run A (cold): data is read from remote storage
SELECT l_shipmode,
       YEAR(l_shipdate)                              AS ship_year,
       COUNT(*)                                      AS line_items,
       SUM(l_extendedprice * (1 - l_discount))       AS net_revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF10.LINEITEM
GROUP BY 1, 2
ORDER BY 1, 2;
SET q_cold = LAST_QUERY_ID();

-- Run B (warm warehouse cache): run the SAME query again.
-- Query Profile -> "Percentage scanned from cache" should now be high, and it's faster.
SELECT l_shipmode, YEAR(l_shipdate) AS ship_year, COUNT(*) AS line_items,
       SUM(l_extendedprice * (1 - l_discount)) AS net_revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF10.LINEITEM
GROUP BY 1, 2 ORDER BY 1, 2;
SET q_warm = LAST_QUERY_ID();

-- Cold vs. warm: how much was read from the warehouse's local cache?
SELECT 'A: cold' AS run, operator_statistics:io:percentage_scanned_from_cache::FLOAT AS pct_from_cache,
       operator_statistics:io:bytes_scanned::NUMBER AS bytes_scanned
FROM TABLE(GET_QUERY_OPERATOR_STATS($q_cold)) WHERE operator_type = 'TableScan'
UNION ALL
SELECT 'B: warm', operator_statistics:io:percentage_scanned_from_cache::FLOAT,
       operator_statistics:io:bytes_scanned::NUMBER
FROM TABLE(GET_QUERY_OPERATOR_STATS($q_warm)) WHERE operator_type = 'TableScan';

-- Run C (result cache): enable it and run twice. The second run returns in milliseconds
-- with NO warehouse compute: the result is reused for 24 hours if the data hasn't changed.
ALTER SESSION SET USE_CACHED_RESULT = TRUE;
SELECT l_shipmode, YEAR(l_shipdate) AS ship_year, COUNT(*) AS line_items,
       SUM(l_extendedprice * (1 - l_discount)) AS net_revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF10.LINEITEM
GROUP BY 1, 2 ORDER BY 1, 2;
SELECT l_shipmode, YEAR(l_shipdate) AS ship_year, COUNT(*) AS line_items,
       SUM(l_extendedprice * (1 - l_discount)) AS net_revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF10.LINEITEM
GROUP BY 1, 2 ORDER BY 1, 2;

-- Compare the four runs side by side (run D shows bytes_scanned = 0: served from the result cache)
SELECT query_id, total_elapsed_time / 1000 AS seconds, bytes_scanned, warehouse_name
FROM TABLE(INFORMATION_SCHEMA.QUERY_HISTORY_BY_SESSION(RESULT_LIMIT => 20))
WHERE query_text ILIKE 'SELECT l_shipmode%'
ORDER BY start_time;
