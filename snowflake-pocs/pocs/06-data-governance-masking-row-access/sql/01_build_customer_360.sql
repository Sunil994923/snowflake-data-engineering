-- =============================================================================
-- POC 06 · Step 1 — A sensitive analytics table to protect
-- Run as: SNOWMART_ADMIN
-- =============================================================================
USE ROLE SNOWMART_ADMIN;
USE WAREHOUSE SNOWMART_TRANSFORM_WH;

-- One row per customer with PII (name, email, phone) and revenue: exactly what must be governed.
CREATE OR REPLACE TABLE SNOWMART.ANALYTICS.CUSTOMER_360 AS
SELECT c.customer_id,
       c.first_name || ' ' || c.last_name                          AS full_name,
       c.email,
       c.phone,
       c.city,
       c.region,
       c.loyalty_tier,
       COUNT(o.order_id)                                           AS orders,
       COALESCE(SUM(o.quantity * o.unit_price), 0)                 AS revenue
FROM SNOWMART.RAW.CUSTOMERS c
LEFT JOIN SNOWMART.RAW.ORDERS o
       ON o.customer_id = c.customer_id
      AND o.status IN ('COMPLETED', 'SHIPPED')
GROUP BY ALL;

SELECT COUNT(*) AS customers FROM SNOWMART.ANALYTICS.CUSTOMER_360;   -- 200

-- Regional analyst roles (inherit read access from SNOWMART_ANALYST)
USE ROLE SECURITYADMIN;
CREATE ROLE IF NOT EXISTS ANALYST_NORTH;
CREATE ROLE IF NOT EXISTS ANALYST_SOUTH;
GRANT ROLE SNOWMART_ANALYST TO ROLE ANALYST_NORTH;
GRANT ROLE SNOWMART_ANALYST TO ROLE ANALYST_SOUTH;
GRANT ROLE ANALYST_NORTH TO ROLE SNOWMART_ADMIN;    -- keep the hierarchy tidy
GRANT ROLE ANALYST_SOUTH TO ROLE SNOWMART_ADMIN;
SET my_user = CURRENT_USER();
GRANT ROLE ANALYST_NORTH TO USER IDENTIFIER($my_user);
GRANT ROLE ANALYST_SOUTH TO USER IDENTIFIER($my_user);
