-- =============================================================================
-- POC 02 · Step 4 — Create RAW tables and load them with COPY INTO
-- =============================================================================
USE ROLE SNOWMART_ENGINEER;
USE WAREHOUSE SNOWMART_LOAD_WH;
USE SCHEMA SNOWMART.RAW;

CREATE OR REPLACE TABLE CUSTOMERS (
    customer_id   NUMBER(10)    NOT NULL,
    first_name    VARCHAR(50),
    last_name     VARCHAR(50),
    email         VARCHAR(255),
    phone         VARCHAR(20),
    city          VARCHAR(50),
    region        VARCHAR(10),
    signup_date   DATE,
    loyalty_tier  VARCHAR(10),
    _loaded_at    TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP()
);

CREATE OR REPLACE TABLE PRODUCTS (
    product_id    NUMBER(10)    NOT NULL,
    product_name  VARCHAR(100),
    category      VARCHAR(50),
    unit_price    NUMBER(12, 2),
    _loaded_at    TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP()
);

-- Audit columns (_source_file, _loaded_at) make every row traceable back to its file.
CREATE OR REPLACE TABLE ORDERS (
    order_id      NUMBER(12)    NOT NULL,
    customer_id   NUMBER(10),
    product_id    NUMBER(10),
    quantity      NUMBER(6),
    unit_price    NUMBER(12, 2),
    order_ts      TIMESTAMP_NTZ,
    status        VARCHAR(20),
    channel       VARCHAR(10),
    _source_file  VARCHAR(500),
    _loaded_at    TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP()
);

-- Master data: straight column-to-column load.
COPY INTO CUSTOMERS (customer_id, first_name, last_name, email, phone, city, region, signup_date, loyalty_tier)
FROM @SNOWMART_STAGE/master/
PATTERN = '.*customers[.]csv.*';

COPY INTO PRODUCTS (product_id, product_name, category, unit_price)
FROM @SNOWMART_STAGE/master/
PATTERN = '.*products[.]csv.*';

-- Orders: COPY with a transformation, adding the source file name to each row.
-- PATTERN is a regex; '([.]gz)?' also matches files Snowflake compressed on upload.
COPY INTO ORDERS (order_id, customer_id, product_id, quantity, unit_price, order_ts, status, channel, _source_file)
FROM (
    SELECT $1, $2, $3, $4, $5, $6, $7, $8, METADATA$FILENAME
    FROM @SNOWMART_STAGE/orders/
)
PATTERN  = '.*orders_2026_[0-9]{2}[.]csv([.]gz)?'
ON_ERROR = ABORT_STATEMENT;      -- default: any bad row fails the whole load (safest for financial data)

-- Run the SAME COPY again. Snowflake keeps 64 days of load metadata per table, so
-- already-loaded files are skipped: "Copy executed with 0 files processed."
-- This makes loads idempotent, so retries never create duplicates.
COPY INTO ORDERS (order_id, customer_id, product_id, quantity, unit_price, order_ts, status, channel, _source_file)
FROM (
    SELECT $1, $2, $3, $4, $5, $6, $7, $8, METADATA$FILENAME
    FROM @SNOWMART_STAGE/orders/
)
PATTERN = '.*orders_2026_[0-9]{2}[.]csv([.]gz)?';

-- (Don't run) FORCE = TRUE ignores load metadata and WOULD load duplicates.

SELECT 'CUSTOMERS' AS table_name, COUNT(*) AS row_count FROM CUSTOMERS
UNION ALL SELECT 'PRODUCTS', COUNT(*) FROM PRODUCTS
UNION ALL SELECT 'ORDERS',   COUNT(*) FROM ORDERS;
