-- =============================================================================
-- POC 02 · Step 5 — Handling bad data: validate first, then load what's good
-- File: @SNOWMART_STAGE/bad/orders_with_errors.csv (5 rows, 3 of them broken)
-- =============================================================================
USE ROLE SNOWMART_ENGINEER;
USE WAREHOUSE SNOWMART_LOAD_WH;
USE SCHEMA SNOWMART.RAW;

-- Separate table so the bad-data experiment never touches the real ORDERS table.
CREATE OR REPLACE TABLE ORDERS_ERROR_TEST (
    order_id NUMBER(12), customer_id NUMBER(10), product_id NUMBER(10), quantity NUMBER(6),
    unit_price NUMBER(12, 2), order_ts TIMESTAMP_NTZ, status VARCHAR(20), channel VARCHAR(10)
);

-- 5a. Dry run: VALIDATION_MODE parses the file and returns errors WITHOUT loading anything.
COPY INTO ORDERS_ERROR_TEST
FROM @SNOWMART_STAGE/bad/
VALIDATION_MODE = RETURN_ERRORS;

-- 5b. Load the good rows and skip the bad ones.
COPY INTO ORDERS_ERROR_TEST
FROM @SNOWMART_STAGE/bad/
ON_ERROR = CONTINUE;
-- Result row: status = PARTIALLY_LOADED, rows_parsed = 5, rows_loaded = 2, errors_seen = 3

-- 5c. Retrieve every rejected row from the last COPY so it can be fixed and replayed.
SELECT error, line, character, column_name, rejected_record
FROM TABLE(VALIDATE(ORDERS_ERROR_TEST, JOB_ID => '_last'));

-- 5d. What was loaded?
SELECT * FROM ORDERS_ERROR_TEST ORDER BY order_id;    -- 200001 and 200005

-- 5e. Load audit trail for the main table: what was loaded, when, and how it went.
SELECT file_name, status, row_count, row_parsed, first_error_message, last_load_time
FROM TABLE(SNOWMART.INFORMATION_SCHEMA.COPY_HISTORY(
        TABLE_NAME => 'SNOWMART.RAW.ORDERS',
        START_TIME => DATEADD(HOUR, -24, CURRENT_TIMESTAMP())))
ORDER BY last_load_time;

DROP TABLE ORDERS_ERROR_TEST;
