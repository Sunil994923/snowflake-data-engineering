-- =============================================================================
-- POC 07 · Step 3 — Micro-partition pruning and clustering
-- Two copies of the same 60M rows: one shuffled, one sorted by ship date.
-- Cost: a few minutes on an X-Small warehouse. Tables are dropped at the end.
-- =============================================================================
USE ROLE SNOWMART_ENGINEER;
USE WAREHOUSE SNOWMART_TRANSFORM_WH;
USE SCHEMA SNOWMART.STAGING;
ALTER SESSION SET USE_CACHED_RESULT = FALSE;

CREATE OR REPLACE TRANSIENT TABLE LINEITEM_SHUFFLED AS
SELECT * FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF10.LINEITEM ORDER BY RANDOM();

CREATE OR REPLACE TRANSIENT TABLE LINEITEM_SORTED AS
SELECT * FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF10.LINEITEM ORDER BY l_shipdate;

-- How well is each table clustered on L_SHIPDATE?
--   average_depth ~1  -> each date lives in very few micro-partitions (great pruning)
--   average_depth high -> every date is spread across almost every partition (no pruning)
SELECT SYSTEM$CLUSTERING_INFORMATION('LINEITEM_SHUFFLED', '(l_shipdate)');
SELECT SYSTEM$CLUSTERING_INFORMATION('LINEITEM_SORTED',   '(l_shipdate)');

-- Same selective query on both tables
SELECT COUNT(*) AS line_items, SUM(l_extendedprice) AS gross
FROM LINEITEM_SHUFFLED
WHERE l_shipdate BETWEEN '1995-01-01' AND '1995-01-31';
SET q_shuffled = LAST_QUERY_ID();

SELECT COUNT(*) AS line_items, SUM(l_extendedprice) AS gross
FROM LINEITEM_SORTED
WHERE l_shipdate BETWEEN '1995-01-01' AND '1995-01-31';
SET q_sorted = LAST_QUERY_ID();

-- Partitions scanned vs. total, straight from each query's TableScan operator
SELECT 'SHUFFLED' AS table_layout,
       operator_statistics:pruning:partitions_scanned::NUMBER AS partitions_scanned,
       operator_statistics:pruning:partitions_total::NUMBER   AS partitions_total
FROM TABLE(GET_QUERY_OPERATOR_STATS($q_shuffled)) WHERE operator_type = 'TableScan'
UNION ALL
SELECT 'SORTED',
       operator_statistics:pruning:partitions_scanned::NUMBER,
       operator_statistics:pruning:partitions_total::NUMBER
FROM TABLE(GET_QUERY_OPERATOR_STATS($q_sorted)) WHERE operator_type = 'TableScan';

-- In production you'd declare a clustering key and let Automatic Clustering maintain it:
--   ALTER TABLE LINEITEM_SHUFFLED CLUSTER BY (l_shipdate);
-- It reorganises data in the background and COSTS CREDITS, so only use it on large tables
-- (multi-TB) with stable, selective filter columns. Not needed for this demo.

DROP TABLE LINEITEM_SHUFFLED;
DROP TABLE LINEITEM_SORTED;
ALTER SESSION UNSET USE_CACHED_RESULT;
