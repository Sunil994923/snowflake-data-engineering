-- =============================================================================
-- POC 04 · Step 1 — Source table, stream, and the SCD Type 2 dimension
-- Run as: SNOWMART_ENGINEER
-- =============================================================================
USE ROLE SNOWMART_ENGINEER;
USE WAREHOUSE SNOWMART_TRANSFORM_WH;

-- The "CRM feed": a zero-copy clone of RAW.CUSTOMERS (instant, no extra storage until it changes).
-- Working on a clone keeps RAW.CUSTOMERS unchanged for the other POCs' expected results.
CREATE OR REPLACE TABLE SNOWMART.RAW.CRM_CUSTOMERS CLONE SNOWMART.RAW.CUSTOMERS;

-- SCD Type 2 dimension: every change creates a new version; history is never overwritten.
CREATE OR REPLACE TABLE SNOWMART.STAGING.DIM_CUSTOMER_SCD2 (
    customer_sk   NUMBER AUTOINCREMENT START 1 INCREMENT 1,   -- surrogate key (one per version)
    customer_id   NUMBER(10)    NOT NULL,                     -- business key
    first_name    VARCHAR(50),
    last_name     VARCHAR(50),
    email         VARCHAR(255),
    city          VARCHAR(50),
    region        VARCHAR(10),
    loyalty_tier  VARCHAR(10),
    valid_from    TIMESTAMP_LTZ NOT NULL,
    valid_to      TIMESTAMP_LTZ,                              -- NULL while the version is current
    is_current    BOOLEAN       NOT NULL,
    is_deleted    BOOLEAN       NOT NULL DEFAULT FALSE
);

-- Initial (full) load: one current version per customer.
INSERT INTO SNOWMART.STAGING.DIM_CUSTOMER_SCD2
    (customer_id, first_name, last_name, email, city, region, loyalty_tier, valid_from, valid_to, is_current)
SELECT customer_id, first_name, last_name, email, city, region, loyalty_tier,
       CURRENT_TIMESTAMP(), NULL, TRUE
FROM SNOWMART.RAW.CRM_CUSTOMERS;

-- A STANDARD stream records inserts, updates and deletes made to the table AFTER this point.
-- It stores no data itself, only an offset into the table's change history.
CREATE OR REPLACE STREAM SNOWMART.RAW.CRM_CUSTOMERS_STREAM
    ON TABLE SNOWMART.RAW.CRM_CUSTOMERS
    COMMENT = 'CDC feed for DIM_CUSTOMER_SCD2';

-- Audit table written by the child task
CREATE OR REPLACE TABLE SNOWMART.STAGING.SCD2_RUN_LOG (
    run_at          TIMESTAMP_LTZ,
    total_versions  NUMBER,
    current_rows    NUMBER,
    history_rows    NUMBER
);

SELECT COUNT(*) AS dim_rows FROM SNOWMART.STAGING.DIM_CUSTOMER_SCD2;                -- 200
SELECT SYSTEM$STREAM_HAS_DATA('SNOWMART.RAW.CRM_CUSTOMERS_STREAM') AS has_data;     -- FALSE
