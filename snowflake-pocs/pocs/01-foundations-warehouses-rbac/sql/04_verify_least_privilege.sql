-- =============================================================================
-- POC 01 · Step 4 — Prove the access model works (positive AND negative tests)
-- =============================================================================

-- IMPORTANT: newer accounts activate ALL your granted roles as "secondary roles" by default.
-- With them on, the negative tests below would wrongly succeed because SNOWMART_ADMIN's
-- privileges stay active. Turn them off so only the primary role counts.
USE SECONDARY ROLES NONE;

-- 4a. ENGINEER can create a table in RAW
USE ROLE SNOWMART_ENGINEER;
USE WAREHOUSE SNOWMART_TRANSFORM_WH;
CREATE OR REPLACE TABLE SNOWMART.RAW.RBAC_SMOKE_TEST (id INT, note STRING);
INSERT INTO SNOWMART.RAW.RBAC_SMOKE_TEST VALUES (1, 'engineer can write RAW');

-- 4b. ENGINEER publishes a table to ANALYTICS
CREATE OR REPLACE TABLE SNOWMART.ANALYTICS.RBAC_SMOKE_TEST AS
SELECT 1 AS id, 'visible to analysts via FUTURE grant' AS note;

-- 4c. ANALYST can read ANALYTICS...
USE ROLE SNOWMART_ANALYST;
USE WAREHOUSE SNOWMART_ANALYTICS_WH;
SELECT * FROM SNOWMART.ANALYTICS.RBAC_SMOKE_TEST;      -- expected: 1 row

-- 4d. ...but NOT RAW. This statement is SUPPOSED to fail with:
--     "Schema 'SNOWMART.RAW' does not exist or not authorized."
SELECT * FROM SNOWMART.RAW.RBAC_SMOKE_TEST;

-- 4e. ANALYST cannot use the loading warehouse. Also SUPPOSED to fail:
--     "No active warehouse selected..." / "Object does not exist, or operation cannot be performed."
USE WAREHOUSE SNOWMART_LOAD_WH;

-- 4f. Inspect what a role can do
USE ROLE SECURITYADMIN;
SHOW GRANTS TO ROLE SNOWMART_ANALYST;

-- Restore the default behaviour for the rest of the lab
USE SECONDARY ROLES ALL;

-- Clean up smoke-test objects
USE ROLE SNOWMART_ENGINEER;
DROP TABLE IF EXISTS SNOWMART.RAW.RBAC_SMOKE_TEST;
DROP TABLE IF EXISTS SNOWMART.ANALYTICS.RBAC_SMOKE_TEST;
