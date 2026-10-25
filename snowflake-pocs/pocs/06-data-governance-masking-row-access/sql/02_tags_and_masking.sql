-- =============================================================================
-- POC 06 · Step 2 — Classify PII with tags, protect it with dynamic data masking
-- Run as: SNOWMART_ADMIN
-- =============================================================================
USE ROLE SNOWMART_ADMIN;
USE WAREHOUSE SNOWMART_TRANSFORM_WH;
USE SCHEMA SNOWMART.GOVERNANCE;

-- ---- Classification: a tag records WHAT kind of sensitive data a column holds ----
CREATE OR REPLACE TAG PII_TYPE
    ALLOWED_VALUES 'NAME', 'EMAIL', 'PHONE'
    COMMENT = 'Personally identifiable information classification';

ALTER TABLE SNOWMART.ANALYTICS.CUSTOMER_360 MODIFY COLUMN full_name SET TAG PII_TYPE = 'NAME';
ALTER TABLE SNOWMART.ANALYTICS.CUSTOMER_360 MODIFY COLUMN email     SET TAG PII_TYPE = 'EMAIL';
ALTER TABLE SNOWMART.ANALYTICS.CUSTOMER_360 MODIFY COLUMN phone     SET TAG PII_TYPE = 'PHONE';

-- Which columns are tagged?
SELECT column_name, tag_name, tag_value
FROM TABLE(SNOWMART.INFORMATION_SCHEMA.TAG_REFERENCES_ALL_COLUMNS(
        'SNOWMART.ANALYTICS.CUSTOMER_360', 'table'));

-- ---- Protection: masking policies decide WHAT each role sees, at query time ----
-- IS_ROLE_IN_SESSION also counts roles inherited through the hierarchy.
CREATE OR REPLACE MASKING POLICY EMAIL_MASK AS (val STRING) RETURNS STRING ->
    CASE
        WHEN IS_ROLE_IN_SESSION('SNOWMART_ADMIN') THEN val                          -- full value
        ELSE REGEXP_REPLACE(val, '^[^@]+', '*****')                                 -- *****@example.com
    END;

CREATE OR REPLACE MASKING POLICY PHONE_MASK AS (val STRING) RETURNS STRING ->
    CASE
        WHEN IS_ROLE_IN_SESSION('SNOWMART_ADMIN') THEN val
        ELSE 'XXXXXXXX' || RIGHT(val, 4)                                            -- last 4 digits only
    END;

CREATE OR REPLACE MASKING POLICY NAME_MASK AS (val STRING) RETURNS STRING ->
    CASE
        WHEN IS_ROLE_IN_SESSION('SNOWMART_ADMIN') THEN val
        ELSE LEFT(val, 1) || '****'                                                 -- initial only
    END;

ALTER TABLE SNOWMART.ANALYTICS.CUSTOMER_360 MODIFY COLUMN email     SET MASKING POLICY EMAIL_MASK;
ALTER TABLE SNOWMART.ANALYTICS.CUSTOMER_360 MODIFY COLUMN phone     SET MASKING POLICY PHONE_MASK;
ALTER TABLE SNOWMART.ANALYTICS.CUSTOMER_360 MODIFY COLUMN full_name SET MASKING POLICY NAME_MASK;

-- Where is each policy applied?
SELECT policy_name, ref_entity_name, ref_column_name, policy_kind
FROM TABLE(SNOWMART.INFORMATION_SCHEMA.POLICY_REFERENCES(
        REF_ENTITY_NAME => 'SNOWMART.ANALYTICS.CUSTOMER_360', REF_ENTITY_DOMAIN => 'table'));
