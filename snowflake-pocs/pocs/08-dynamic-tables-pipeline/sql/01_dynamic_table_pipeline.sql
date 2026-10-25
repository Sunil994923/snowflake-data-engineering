-- =============================================================================
-- POC 08 · Step 1 — A declarative pipeline with dynamic tables
-- Run as: SNOWMART_ENGINEER
-- =============================================================================
USE ROLE SNOWMART_ENGINEER;
USE WAREHOUSE SNOWMART_TRANSFORM_WH;

-- Isolated copy of the orders table: we'll insert "new" orders without changing RAW.ORDERS.
CREATE OR REPLACE TABLE SNOWMART.RAW.ORDERS_LIVE CLONE SNOWMART.RAW.ORDERS;

-- Layer 1: enriched order lines. TARGET_LAG = DOWNSTREAM means "refresh only as often as the
-- tables that depend on me need", so no lag of its own to maintain.
CREATE OR REPLACE DYNAMIC TABLE SNOWMART.STAGING.DT_ORDERS_ENRICHED
    TARGET_LAG = DOWNSTREAM
    WAREHOUSE  = SNOWMART_TRANSFORM_WH
AS
SELECT o.order_id,
       o.order_ts,
       o.order_ts::DATE                  AS order_date,
       o.status,
       o.channel,
       o.customer_id,
       c.first_name || ' ' || c.last_name AS customer_name,
       c.region,
       c.loyalty_tier,
       o.product_id,
       p.category,
       o.quantity,
       o.unit_price,
       o.quantity * o.unit_price          AS line_amount,
       o.status IN ('COMPLETED', 'SHIPPED') AS is_revenue
FROM SNOWMART.RAW.ORDERS_LIVE o
JOIN SNOWMART.RAW.CUSTOMERS  c ON c.customer_id = o.customer_id
JOIN SNOWMART.RAW.PRODUCTS   p ON p.product_id  = o.product_id;

-- Layer 2: business-ready aggregates, kept at most 1 hour stale automatically.
-- (Use a lag like '1 minute' for near real time; shorter lag = more refreshes = more credits.)
CREATE OR REPLACE DYNAMIC TABLE SNOWMART.ANALYTICS.DT_CATEGORY_REVENUE
    TARGET_LAG = '1 hour'
    WAREHOUSE  = SNOWMART_TRANSFORM_WH
AS
SELECT category, COUNT(*) AS orders, SUM(line_amount) AS revenue
FROM SNOWMART.STAGING.DT_ORDERS_ENRICHED
WHERE is_revenue
GROUP BY category;

CREATE OR REPLACE DYNAMIC TABLE SNOWMART.ANALYTICS.DT_CUSTOMER_LTV
    TARGET_LAG = '1 hour'
    WAREHOUSE  = SNOWMART_TRANSFORM_WH
AS
SELECT customer_id, customer_name, loyalty_tier, region,
       COUNT(*)          AS orders,
       SUM(line_amount)  AS lifetime_revenue,
       MAX(order_ts)     AS last_order_ts
FROM SNOWMART.STAGING.DT_ORDERS_ENRICHED
WHERE is_revenue
GROUP BY customer_id, customer_name, loyalty_tier, region;

CREATE OR REPLACE DYNAMIC TABLE SNOWMART.ANALYTICS.DT_DAILY_REVENUE
    TARGET_LAG = '1 hour'
    WAREHOUSE  = SNOWMART_TRANSFORM_WH
AS
SELECT order_date, channel, COUNT(*) AS orders, SUM(line_amount) AS revenue
FROM SNOWMART.STAGING.DT_ORDERS_ENRICHED
WHERE is_revenue
GROUP BY order_date, channel;

-- Inspect: refresh mode (INCREMENTAL or FULL), lag and state
SHOW DYNAMIC TABLES IN DATABASE SNOWMART;
