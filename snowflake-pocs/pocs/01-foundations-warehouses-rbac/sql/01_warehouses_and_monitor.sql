-- =============================================================================
-- POC 01 · Step 1 — Virtual warehouses and a resource monitor
-- Run as: SYSADMIN for warehouses, ACCOUNTADMIN for the resource monitor
-- =============================================================================
-- Best practice: day-to-day objects are created by SYSADMIN, not ACCOUNTADMIN.
USE ROLE SYSADMIN;

-- One warehouse per workload: loading, transformation and BI never compete for compute,
-- and each one's cost shows up separately in usage reports.
CREATE WAREHOUSE IF NOT EXISTS SNOWMART_LOAD_WH
    WAREHOUSE_SIZE      = 'XSMALL'
    AUTO_SUSPEND        = 60          -- seconds idle before suspending (billing stops)
    AUTO_RESUME         = TRUE        -- wakes up automatically when a query arrives
    INITIALLY_SUSPENDED = TRUE        -- don't start billing at creation time
    COMMENT             = 'SnowMart: COPY INTO / ingestion';

CREATE WAREHOUSE IF NOT EXISTS SNOWMART_TRANSFORM_WH
    WAREHOUSE_SIZE = 'XSMALL' AUTO_SUSPEND = 60 AUTO_RESUME = TRUE INITIALLY_SUSPENDED = TRUE
    COMMENT = 'SnowMart: transformations, tasks, dynamic tables';

CREATE WAREHOUSE IF NOT EXISTS SNOWMART_ANALYTICS_WH
    WAREHOUSE_SIZE = 'XSMALL' AUTO_SUSPEND = 60 AUTO_RESUME = TRUE INITIALLY_SUSPENDED = TRUE
    COMMENT = 'SnowMart: BI and ad-hoc analysis';

-- Resource monitors are account-level objects: only ACCOUNTADMIN can create them.
USE ROLE ACCOUNTADMIN;

-- Guardrail: notify at 75% of the monthly credit budget, suspend the warehouses at 100%.
CREATE OR REPLACE RESOURCE MONITOR SNOWMART_MONITOR
    WITH CREDIT_QUOTA    = 10
         FREQUENCY       = MONTHLY
         START_TIMESTAMP = IMMEDIATELY
    TRIGGERS ON 75  PERCENT DO NOTIFY
             ON 100 PERCENT DO SUSPEND
             ON 110 PERCENT DO SUSPEND_IMMEDIATE;

ALTER WAREHOUSE SNOWMART_LOAD_WH      SET RESOURCE_MONITOR = SNOWMART_MONITOR;
ALTER WAREHOUSE SNOWMART_TRANSFORM_WH SET RESOURCE_MONITOR = SNOWMART_MONITOR;
ALTER WAREHOUSE SNOWMART_ANALYTICS_WH SET RESOURCE_MONITOR = SNOWMART_MONITOR;

-- Verify
SHOW WAREHOUSES LIKE 'SNOWMART%';
SHOW RESOURCE MONITORS LIKE 'SNOWMART%';
