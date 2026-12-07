-- =============================================================================
-- POC 02 · Step 3 — Inspect files BEFORE loading them
-- =============================================================================
USE ROLE SNOWMART_ENGINEER;
USE WAREHOUSE SNOWMART_LOAD_WH;
USE SCHEMA SNOWMART.RAW;

-- Query a staged file directly with positional columns ($1, $2 ...) plus file metadata.
SELECT METADATA$FILENAME        AS file_name,
       METADATA$FILE_ROW_NUMBER AS row_num,
       $1 AS order_id, $2 AS customer_id, $3 AS product_id, $4 AS quantity,
       $5 AS unit_price, $6 AS order_ts, $7 AS status, $8 AS channel
FROM @SNOWMART_STAGE/orders/ (FILE_FORMAT => 'CSV_FORMAT')
LIMIT 10;

-- How many rows does each file hold?
SELECT METADATA$FILENAME AS file_name, COUNT(*) AS row_count
FROM @SNOWMART_STAGE/orders/ (FILE_FORMAT => 'CSV_FORMAT')
GROUP BY 1
ORDER BY 1;

-- Let Snowflake infer column names and types from the header row.
SELECT column_name, type, nullable, order_id
FROM TABLE(INFER_SCHEMA(
        LOCATION    => '@SNOWMART_STAGE/orders/',
        FILE_FORMAT => 'CSV_HEADER_FORMAT'))
ORDER BY order_id;
