-- =============================================================================
-- POC 02 · Step 1 — File formats and an internal stage
-- Run as: SNOWMART_ENGINEER
-- =============================================================================
USE ROLE SNOWMART_ENGINEER;
USE WAREHOUSE SNOWMART_LOAD_WH;
USE SCHEMA SNOWMART.RAW;

-- A file format describes HOW to parse files; define it once and reuse it everywhere.
CREATE OR REPLACE FILE FORMAT CSV_FORMAT
    TYPE                          = CSV
    SKIP_HEADER                   = 1
    FIELD_OPTIONALLY_ENCLOSED_BY  = '"'
    NULL_IF                       = ('', 'NULL', 'null')
    EMPTY_FIELD_AS_NULL           = TRUE
    TRIM_SPACE                    = TRUE
    ERROR_ON_COLUMN_COUNT_MISMATCH = TRUE     -- a short/long row is an error, not silently shifted data
    COMMENT = 'Standard CSV with a header row';

-- Variant used only for schema inference: reads column names from the header.
CREATE OR REPLACE FILE FORMAT CSV_HEADER_FORMAT
    TYPE = CSV PARSE_HEADER = TRUE FIELD_OPTIONALLY_ENCLOSED_BY = '"';

CREATE OR REPLACE FILE FORMAT JSON_FORMAT
    TYPE = JSON
    STRIP_OUTER_ARRAY = FALSE                 -- our file is newline-delimited JSON (one object per line)
    COMMENT = 'NDJSON events';

-- A named internal stage: Snowflake-managed storage where files wait before COPY INTO.
CREATE OR REPLACE STAGE SNOWMART_STAGE
    FILE_FORMAT = CSV_FORMAT
    COMMENT = 'Landing area for SnowMart source files';

-- ---------------------------------------------------------------------------
-- NOW UPLOAD THE FILES (see README Step 2), into these folders of the stage:
--   data/customers.csv, data/products.csv  ->  @SNOWMART_STAGE/master/
--   data/orders/*.csv                       ->  @SNOWMART_STAGE/orders/
--   data/bad/orders_with_errors.csv         ->  @SNOWMART_STAGE/bad/
--   data/events/*.json                      ->  @SNOWMART_STAGE/events/
-- ---------------------------------------------------------------------------

-- After uploading, verify:
LIST @SNOWMART_STAGE;
