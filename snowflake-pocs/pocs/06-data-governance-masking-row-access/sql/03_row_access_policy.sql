-- =============================================================================
-- POC 06 · Step 3 — Row-level security: each regional analyst sees only their region
-- Run as: SNOWMART_ADMIN
-- =============================================================================
USE ROLE SNOWMART_ADMIN;
USE WAREHOUSE SNOWMART_TRANSFORM_WH;
USE SCHEMA SNOWMART.GOVERNANCE;

-- Mapping table: access rules are DATA, so adding a region or role needs no code change.
CREATE OR REPLACE TABLE REGION_ACCESS (role_name VARCHAR, region VARCHAR);
INSERT INTO REGION_ACCESS VALUES
    ('ANALYST_NORTH', 'NORTH'),
    ('ANALYST_SOUTH', 'SOUTH');

CREATE OR REPLACE ROW ACCESS POLICY REGION_RAP AS (region_value VARCHAR) RETURNS BOOLEAN ->
    IS_ROLE_IN_SESSION('SNOWMART_ADMIN')                       -- admins see every row
    OR EXISTS (
        SELECT 1
        FROM SNOWMART.GOVERNANCE.REGION_ACCESS m
        WHERE m.region = region_value
          AND IS_ROLE_IN_SESSION(m.role_name)
    );                                                          -- everyone else: no row (default deny)

ALTER TABLE SNOWMART.ANALYTICS.CUSTOMER_360 ADD ROW ACCESS POLICY REGION_RAP ON (region);
