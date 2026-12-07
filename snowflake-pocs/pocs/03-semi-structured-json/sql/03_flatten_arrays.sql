-- =============================================================================
-- POC 03 · Step 3 — Explode arrays with LATERAL FLATTEN
-- =============================================================================
USE ROLE SNOWMART_ENGINEER;
USE WAREHOUSE SNOWMART_TRANSFORM_WH;
USE SCHEMA SNOWMART.RAW;

-- FLATTEN turns each element of raw:items into its own row.
--   i.value  -> the array element (an object)
--   i.index  -> its position in the array
SELECT
    e.raw:event_id::STRING        AS event_id,
    e.raw:event_type::STRING      AS event_type,
    i.index                       AS item_position,
    i.value:product_id::NUMBER    AS product_id,
    i.value:qty::NUMBER           AS qty,
    i.value:price::NUMBER(12, 2)  AS price
FROM CLICKSTREAM_EVENTS e,
     LATERAL FLATTEN(INPUT => e.raw:items) i
ORDER BY event_id, item_position
LIMIT 20;

-- Item rows, units and amount per event type
SELECT e.raw:event_type::STRING                          AS event_type,
       COUNT(*)                                          AS item_rows,
       SUM(i.value:qty::NUMBER)                          AS units,
       SUM(i.value:qty::NUMBER * i.value:price::NUMBER)  AS amount
FROM CLICKSTREAM_EVENTS e,
     LATERAL FLATTEN(INPUT => e.raw:items) i
GROUP BY 1
ORDER BY 1;

-- FLATTEN drops rows whose array is missing (page views). OUTER => TRUE keeps them with NULLs.
SELECT COUNT(*) AS rows_inner FROM CLICKSTREAM_EVENTS e, LATERAL FLATTEN(INPUT => e.raw:items) i;               -- 396
SELECT COUNT(*) AS rows_outer FROM CLICKSTREAM_EVENTS e, LATERAL FLATTEN(INPUT => e.raw:items, OUTER => TRUE) i; -- 691

-- Join JSON with relational data: which categories get added to carts most?
SELECT p.category,
       COUNT(*)                 AS cart_adds,
       SUM(i.value:qty::NUMBER) AS units
FROM CLICKSTREAM_EVENTS e,
     LATERAL FLATTEN(INPUT => e.raw:items) i
JOIN PRODUCTS p ON p.product_id = i.value:product_id::NUMBER
WHERE e.raw:event_type::STRING = 'add_to_cart'
GROUP BY 1
ORDER BY cart_adds DESC;
