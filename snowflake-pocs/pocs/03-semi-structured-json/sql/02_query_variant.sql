-- =============================================================================
-- POC 03 · Step 2 — Query nested JSON with path notation and casting
-- =============================================================================
USE ROLE SNOWMART_ENGINEER;
USE WAREHOUSE SNOWMART_TRANSFORM_WH;
USE SCHEMA SNOWMART.RAW;

-- raw:field         -> top-level key (colon)
-- raw:a.b.c         -> nested keys (dots)
-- ::type            -> cast; without it you get VARIANT values (strings display with "quotes")
SELECT
    raw:event_id::STRING                     AS event_id,
    raw:event_ts::TIMESTAMP_TZ               AS event_ts,
    raw:event_type::STRING                   AS event_type,
    raw:user.customer_id::NUMBER             AS customer_id,
    raw:user.device.type::STRING             AS device_type,
    raw:user.device.os::STRING               AS device_os,
    raw:page::STRING                         AS page,
    ARRAY_SIZE(raw:items)                    AS item_count,     -- NULL for page views (no items key)
    TYPEOF(raw:items)                        AS items_type      -- ARRAY or NULL
FROM CLICKSTREAM_EVENTS
LIMIT 10;

-- Compare: without a cast, values are VARIANT
SELECT raw:event_type AS as_variant, raw:event_type::STRING AS as_string FROM CLICKSTREAM_EVENTS LIMIT 1;

-- Events by type
SELECT raw:event_type::STRING AS event_type, COUNT(*) AS events
FROM CLICKSTREAM_EVENTS
GROUP BY 1
ORDER BY 2 DESC;

-- Events by device
SELECT raw:user.device.type::STRING AS device_type, COUNT(*) AS events
FROM CLICKSTREAM_EVENTS
GROUP BY 1
ORDER BY 2 DESC;

-- Schema evolution: a new field appears in the source. Nothing breaks.
-- (INSERT ... VALUES can't call PARSE_JSON, so use INSERT ... SELECT.)
INSERT INTO CLICKSTREAM_EVENTS (raw, _source_file)
SELECT PARSE_JSON('{"event_id":"evt-99999","event_ts":"2026-06-30T23:59:00Z","event_type":"page_view",
                    "user":{"customer_id":1,"device":{"type":"mobile","os":"ios"}},"page":"/home",
                    "campaign":{"utm_source":"newsletter"}}'), 'manual-test';

SELECT raw:event_id::STRING AS event_id,
       raw:campaign.utm_source::STRING AS utm_source       -- NULL for the 500 older events
FROM CLICKSTREAM_EVENTS
WHERE raw:campaign IS NOT NULL;

-- Remove the test row so the expected outputs stay valid
DELETE FROM CLICKSTREAM_EVENTS WHERE _source_file = 'manual-test';
