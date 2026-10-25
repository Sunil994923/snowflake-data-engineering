-- =============================================================================
-- POC 06 · Step 4 — Same query, four roles, four different results
-- =============================================================================

-- Policies use IS_ROLE_IN_SESSION, which also counts SECONDARY roles. Your user holds
-- SNOWMART_ADMIN, so with secondary roles on, every test would show full data.
USE SECONDARY ROLES NONE;
USE WAREHOUSE SNOWMART_ANALYTICS_WH;

-- The query every role runs
-- (copy it under each USE ROLE below)

-- 1) SNOWMART_ADMIN: all rows, unmasked
USE ROLE SNOWMART_ADMIN;
SELECT region, COUNT(*) AS customers, SUM(orders) AS orders, SUM(revenue) AS revenue
FROM SNOWMART.ANALYTICS.CUSTOMER_360 GROUP BY region ORDER BY region;
SELECT customer_id, full_name, email, phone, region FROM SNOWMART.ANALYTICS.CUSTOMER_360 ORDER BY customer_id LIMIT 3;

-- 2) ANALYST_NORTH: only NORTH rows, PII masked
USE ROLE ANALYST_NORTH;
SELECT region, COUNT(*) AS customers, SUM(orders) AS orders, SUM(revenue) AS revenue
FROM SNOWMART.ANALYTICS.CUSTOMER_360 GROUP BY region ORDER BY region;
SELECT customer_id, full_name, email, phone, region FROM SNOWMART.ANALYTICS.CUSTOMER_360 ORDER BY customer_id LIMIT 3;

-- 3) ANALYST_SOUTH: only SOUTH rows, PII masked
USE ROLE ANALYST_SOUTH;
SELECT region, COUNT(*) AS customers, SUM(orders) AS orders, SUM(revenue) AS revenue
FROM SNOWMART.ANALYTICS.CUSTOMER_360 GROUP BY region ORDER BY region;

-- 4) SNOWMART_ANALYST (no region mapping): zero rows, default deny
USE ROLE SNOWMART_ANALYST;
SELECT COUNT(*) AS visible_rows FROM SNOWMART.ANALYTICS.CUSTOMER_360;

-- Masking still applies to aggregates' inputs, but filters on masked columns see MASKED values:
USE ROLE ANALYST_NORTH;
SELECT COUNT(*) FROM SNOWMART.ANALYTICS.CUSTOMER_360 WHERE email LIKE 'rahul%';   -- 0: they only see *****@...

USE SECONDARY ROLES ALL;   -- restore the default
