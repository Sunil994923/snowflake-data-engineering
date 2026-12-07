-- =============================================================================
-- POC 07 · Step 1 — Sample data and monitoring access
-- =============================================================================
USE ROLE ACCOUNTADMIN;

-- Most accounts already have SNOWFLAKE_SAMPLE_DATA. If yours doesn't, create it from the share:
--   CREATE DATABASE SNOWFLAKE_SAMPLE_DATA FROM SHARE SFC_SAMPLES.SAMPLE_DATA;
GRANT IMPORTED PRIVILEGES ON DATABASE SNOWFLAKE_SAMPLE_DATA TO ROLE SNOWMART_ENGINEER;

-- Read access to ACCOUNT_USAGE (credits, query history) for cost analysis in Step 5
GRANT IMPORTED PRIVILEGES ON DATABASE SNOWFLAKE TO ROLE SNOWMART_ADMIN;

USE ROLE SNOWMART_ENGINEER;
USE WAREHOUSE SNOWMART_TRANSFORM_WH;

-- TPC-H is an industry benchmark schema. Row counts are fixed by the specification.
SELECT 'ORDERS' AS tbl, COUNT(*) AS row_count FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF10.ORDERS      -- 15,000,000
UNION ALL
SELECT 'LINEITEM', COUNT(*) FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF10.LINEITEM;                     -- 59,986,052
-- Notice this returns instantly: COUNT(*) is answered from METADATA, no data scanned.
