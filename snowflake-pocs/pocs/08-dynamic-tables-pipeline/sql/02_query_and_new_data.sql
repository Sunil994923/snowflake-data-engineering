-- =============================================================================
-- POC 08 · Step 2 — Query the pipeline, add new orders, watch it refresh
-- =============================================================================
USE ROLE SNOWMART_ENGINEER;
USE WAREHOUSE SNOWMART_TRANSFORM_WH;
USE DATABASE SNOWMART;

-- Before: revenue by category and top 5 customers
SELECT * FROM ANALYTICS.DT_CATEGORY_REVENUE ORDER BY revenue DESC;

SELECT customer_id, customer_name, loyalty_tier, orders, lifetime_revenue
FROM ANALYTICS.DT_CUSTOMER_LTV
ORDER BY lifetime_revenue DESC, customer_id
LIMIT 5;

-- New orders arrive (two completed, one cancelled, which must NOT count as revenue)
INSERT INTO RAW.ORDERS_LIVE (order_id, customer_id, product_id, quantity, unit_price, order_ts, status, channel)
VALUES (300001, 137, 16, 4, 55016, '2026-07-01 10:00:00', 'COMPLETED', 'WEB'),
       (300002, 137, 16, 1, 55016, '2026-07-01 10:05:00', 'COMPLETED', 'MOBILE'),
       (300003,  52, 16, 2, 55016, '2026-07-01 11:00:00', 'CANCELLED', 'WEB');

-- No code to write: refresh happens automatically within the target lag.
-- To see it now, refresh manually (upstream first, then the consumers).
ALTER DYNAMIC TABLE STAGING.DT_ORDERS_ENRICHED REFRESH;
ALTER DYNAMIC TABLE ANALYTICS.DT_CATEGORY_REVENUE REFRESH;
ALTER DYNAMIC TABLE ANALYTICS.DT_CUSTOMER_LTV REFRESH;
ALTER DYNAMIC TABLE ANALYTICS.DT_DAILY_REVENUE REFRESH;

-- After: customer 137 moves from #3 to #1; Electronics revenue grows by 275,080
SELECT customer_id, customer_name, loyalty_tier, orders, lifetime_revenue
FROM ANALYTICS.DT_CUSTOMER_LTV
ORDER BY lifetime_revenue DESC, customer_id
LIMIT 5;

SELECT * FROM ANALYTICS.DT_CATEGORY_REVENUE ORDER BY revenue DESC;
SELECT * FROM ANALYTICS.DT_DAILY_REVENUE WHERE order_date = '2026-07-01';

-- How did each refresh run? INCREMENTAL means only changed data was processed.
SELECT name, state, refresh_action, refresh_trigger, data_timestamp
FROM TABLE(INFORMATION_SCHEMA.DYNAMIC_TABLE_REFRESH_HISTORY())
WHERE name LIKE 'DT_%'
ORDER BY data_timestamp DESC
LIMIT 20;

-- Analysts can query the results (FUTURE grant from POC 01)...
USE SECONDARY ROLES NONE;
USE ROLE SNOWMART_ANALYST;
USE WAREHOUSE SNOWMART_ANALYTICS_WH;
SELECT COUNT(*) AS customers FROM SNOWMART.ANALYTICS.DT_CUSTOMER_LTV;
USE SECONDARY ROLES ALL;

-- Stop scheduled refreshes when you're done experimenting (saves credits)
USE ROLE SNOWMART_ENGINEER;
ALTER DYNAMIC TABLE SNOWMART.ANALYTICS.DT_CATEGORY_REVENUE SUSPEND;
ALTER DYNAMIC TABLE SNOWMART.ANALYTICS.DT_CUSTOMER_LTV SUSPEND;
ALTER DYNAMIC TABLE SNOWMART.ANALYTICS.DT_DAILY_REVENUE SUSPEND;
ALTER DYNAMIC TABLE SNOWMART.STAGING.DT_ORDERS_ENRICHED SUSPEND;
