-- =============================================================================
-- POC 03 · Step 4 — Publish typed, relational STAGING views over the raw JSON
-- Downstream users query columns, never JSON paths.
-- =============================================================================
USE ROLE SNOWMART_ENGINEER;
USE WAREHOUSE SNOWMART_TRANSFORM_WH;
USE SCHEMA SNOWMART.STAGING;

CREATE OR REPLACE VIEW STG_EVENTS AS
SELECT
    raw:event_id::STRING                              AS event_id,
    CONVERT_TIMEZONE('UTC', raw:event_ts::TIMESTAMP_TZ)::TIMESTAMP_NTZ AS event_ts_utc,
    raw:event_type::STRING                            AS event_type,
    raw:user.customer_id::NUMBER                      AS customer_id,
    raw:user.device.type::STRING                      AS device_type,
    raw:user.device.os::STRING                        AS device_os,
    raw:page::STRING                                  AS page,
    COALESCE(ARRAY_SIZE(raw:items), 0)                AS item_count
FROM SNOWMART.RAW.CLICKSTREAM_EVENTS;

CREATE OR REPLACE VIEW STG_EVENT_ITEMS AS
SELECT
    e.raw:event_id::STRING        AS event_id,
    e.raw:event_type::STRING      AS event_type,
    i.index                       AS item_position,
    i.value:product_id::NUMBER    AS product_id,
    i.value:qty::NUMBER           AS quantity,
    i.value:price::NUMBER(12, 2)  AS unit_price
FROM SNOWMART.RAW.CLICKSTREAM_EVENTS e,
     LATERAL FLATTEN(INPUT => e.raw:items) i;

-- Funnel: how many customers viewed, added to cart, purchased?
SELECT event_type, COUNT(DISTINCT customer_id) AS customers, COUNT(*) AS events
FROM STG_EVENTS
GROUP BY 1
ORDER BY events DESC;

SELECT COUNT(*) AS row_count FROM STG_EVENT_ITEMS;   -- expected: 396
