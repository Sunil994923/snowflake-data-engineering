-- =============================================================================
-- POC 03 · Step 1 — Load newline-delimited JSON into a VARIANT column
-- Prerequisite: data/events/clickstream_2026_06.json uploaded to @SNOWMART_STAGE/events/ (POC 02, Step 2)
-- =============================================================================
USE ROLE SNOWMART_ENGINEER;
USE WAREHOUSE SNOWMART_LOAD_WH;
USE SCHEMA SNOWMART.RAW;

-- Land JSON as-is: one VARIANT column holds the whole document ("schema-on-read").
CREATE OR REPLACE TABLE CLICKSTREAM_EVENTS (
    raw           VARIANT,
    _source_file  VARCHAR(500),
    _loaded_at    TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP()
);

COPY INTO CLICKSTREAM_EVENTS (raw, _source_file)
FROM (SELECT $1, METADATA$FILENAME FROM @SNOWMART_STAGE/events/)
FILE_FORMAT = (FORMAT_NAME = 'JSON_FORMAT')
PATTERN     = '.*[.]json([.]gz)?';

SELECT COUNT(*) AS events FROM CLICKSTREAM_EVENTS;    -- expected: 500

-- Look at one raw document
SELECT raw FROM CLICKSTREAM_EVENTS LIMIT 3;
