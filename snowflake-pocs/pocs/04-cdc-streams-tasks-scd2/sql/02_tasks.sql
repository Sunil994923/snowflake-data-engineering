-- =============================================================================
-- POC 04 · Step 2 — A task graph that applies CDC changes as SCD Type 2
-- =============================================================================
USE ROLE SNOWMART_ENGINEER;
USE WAREHOUSE SNOWMART_TRANSFORM_WH;
USE SCHEMA SNOWMART.STAGING;

-- Root task: runs every minute, but ONLY if the stream has data (otherwise no warehouse
-- starts and no credits are used).
--
-- One MERGE does the whole SCD2 change, using the "double row" pattern:
--   * Each UPDATE/DELETE produces a row keyed by customer_id -> MATCHED -> expire the current version
--   * Each INSERT/UPDATE produces a row with merge_key NULL -> NOT MATCHED -> insert the new version
-- Reading the stream inside a DML statement consumes it: the offset advances on commit.
CREATE OR REPLACE TASK TASK_APPLY_CUSTOMER_CDC
    WAREHOUSE = SNOWMART_TRANSFORM_WH
    SCHEDULE  = '1 MINUTE'
    WHEN SYSTEM$STREAM_HAS_DATA('SNOWMART.RAW.CRM_CUSTOMERS_STREAM')
AS
MERGE INTO SNOWMART.STAGING.DIM_CUSTOMER_SCD2 AS tgt
USING (
    SELECT IFF(v.copy_no = 1, c.customer_id, NULL) AS merge_key, c.*
    FROM (
        SELECT customer_id, first_name, last_name, email, city, region, loyalty_tier,
               CASE
                   WHEN METADATA$ACTION = 'INSERT' AND METADATA$ISUPDATE THEN 'UPDATE'
                   WHEN METADATA$ACTION = 'INSERT'                       THEN 'INSERT'
                   ELSE 'DELETE'
               END AS cdc_action
        FROM SNOWMART.RAW.CRM_CUSTOMERS_STREAM
        -- An UPDATE appears as a DELETE+INSERT pair (both ISUPDATE = TRUE); keep only the INSERT half.
        WHERE NOT (METADATA$ACTION = 'DELETE' AND METADATA$ISUPDATE)
    ) AS c
    -- copy 1 (UPDATE/DELETE): matches the current version -> expire it
    -- copy 2 (INSERT/UPDATE): merge_key NULL never matches -> insert the new version
    JOIN (SELECT 1 AS copy_no UNION ALL SELECT 2) AS v
      ON (v.copy_no = 1 AND c.cdc_action <> 'INSERT')
      OR (v.copy_no = 2 AND c.cdc_action <> 'DELETE')
) AS src
ON  tgt.customer_id = src.merge_key
AND tgt.is_current
WHEN MATCHED THEN UPDATE SET
    tgt.valid_to   = CURRENT_TIMESTAMP(),
    tgt.is_current = FALSE,
    tgt.is_deleted = (src.cdc_action = 'DELETE')
WHEN NOT MATCHED AND src.merge_key IS NULL THEN INSERT
    (customer_id, first_name, last_name, email, city, region, loyalty_tier, valid_from, valid_to, is_current)
VALUES
    (src.customer_id, src.first_name, src.last_name, src.email, src.city, src.region, src.loyalty_tier,
     CURRENT_TIMESTAMP(), NULL, TRUE);

-- Child task: runs after every successful root run (a task graph / DAG).
CREATE OR REPLACE TASK TASK_LOG_SCD2_STATS
    WAREHOUSE = SNOWMART_TRANSFORM_WH
    AFTER TASK_APPLY_CUSTOMER_CDC
AS
INSERT INTO SNOWMART.STAGING.SCD2_RUN_LOG
SELECT CURRENT_TIMESTAMP(), COUNT(*), COUNT_IF(is_current), COUNT_IF(NOT is_current)
FROM SNOWMART.STAGING.DIM_CUSTOMER_SCD2;

-- Tasks are created SUSPENDED. Resume children before the root, or use this helper,
-- which resumes the root and all of its dependents.
SELECT SYSTEM$TASK_DEPENDENTS_ENABLE('SNOWMART.STAGING.TASK_APPLY_CUSTOMER_CDC');

SHOW TASKS IN SCHEMA SNOWMART.STAGING;    -- both tasks: state = started
