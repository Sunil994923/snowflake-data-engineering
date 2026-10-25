-- =============================================================================
-- POC 01 · Step 2 — Functional roles and the role hierarchy
-- Run as: SECURITYADMIN (owns role management) then ACCOUNTADMIN for account privileges
-- =============================================================================
USE ROLE SECURITYADMIN;

CREATE ROLE IF NOT EXISTS SNOWMART_ADMIN    COMMENT = 'Owns SnowMart databases and governance objects';
CREATE ROLE IF NOT EXISTS SNOWMART_ENGINEER COMMENT = 'Loads and transforms data';
CREATE ROLE IF NOT EXISTS SNOWMART_ANALYST  COMMENT = 'Reads curated ANALYTICS data only';

-- Hierarchy: ANALYST -> ENGINEER -> ADMIN -> SYSADMIN.
-- A parent role inherits every privilege of its children, and SYSADMIN stays able to manage
-- everything SnowMart creates (Snowflake's recommended practice).
GRANT ROLE SNOWMART_ANALYST  TO ROLE SNOWMART_ENGINEER;
GRANT ROLE SNOWMART_ENGINEER TO ROLE SNOWMART_ADMIN;
GRANT ROLE SNOWMART_ADMIN    TO ROLE SYSADMIN;

-- Give all three roles to yourself so you can switch between them in this lab.
SET my_user = CURRENT_USER();
GRANT ROLE SNOWMART_ADMIN    TO USER IDENTIFIER($my_user);
GRANT ROLE SNOWMART_ENGINEER TO USER IDENTIFIER($my_user);
GRANT ROLE SNOWMART_ANALYST  TO USER IDENTIFIER($my_user);

-- Warehouse access per workload
GRANT USAGE, OPERATE ON WAREHOUSE SNOWMART_LOAD_WH      TO ROLE SNOWMART_ENGINEER;
GRANT USAGE, OPERATE ON WAREHOUSE SNOWMART_TRANSFORM_WH TO ROLE SNOWMART_ENGINEER;
GRANT USAGE          ON WAREHOUSE SNOWMART_ANALYTICS_WH TO ROLE SNOWMART_ANALYST;

-- Account-level privileges needed by later POCs (granted once here)
USE ROLE ACCOUNTADMIN;
GRANT CREATE DATABASE         ON ACCOUNT TO ROLE SNOWMART_ADMIN;     -- POC 05 cloning
GRANT APPLY MASKING POLICY    ON ACCOUNT TO ROLE SNOWMART_ADMIN;     -- POC 06
GRANT APPLY ROW ACCESS POLICY ON ACCOUNT TO ROLE SNOWMART_ADMIN;     -- POC 06
GRANT APPLY TAG               ON ACCOUNT TO ROLE SNOWMART_ADMIN;     -- POC 06
GRANT EXECUTE TASK            ON ACCOUNT TO ROLE SNOWMART_ENGINEER;  -- POC 04
GRANT EXECUTE MANAGED TASK    ON ACCOUNT TO ROLE SNOWMART_ENGINEER;  -- POC 04 serverless tasks

-- Verify
SHOW GRANTS TO ROLE SNOWMART_ENGINEER;
SHOW GRANTS OF ROLE SNOWMART_ANALYST;
