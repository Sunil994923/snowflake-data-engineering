-- =============================================================================
-- POC 07 · Step 4 — Where do the credits go? (ACCOUNT_USAGE)
-- Note: ACCOUNT_USAGE views lag by up to ~45 min (QUERY_HISTORY) / ~3 h (metering).
-- Run this the day after the other POCs for the most interesting results.
-- =============================================================================
USE ROLE SNOWMART_ADMIN;
USE WAREHOUSE SNOWMART_ANALYTICS_WH;

-- Credits per warehouse, last 7 days
SELECT warehouse_name,
       ROUND(SUM(credits_used), 4)                  AS credits,
       ROUND(SUM(credits_used_compute), 4)          AS compute_credits,
       ROUND(SUM(credits_used_cloud_services), 4)   AS cloud_services_credits
FROM SNOWFLAKE.ACCOUNT_USAGE.WAREHOUSE_METERING_HISTORY
WHERE start_time >= DATEADD(DAY, -7, CURRENT_TIMESTAMP())
GROUP BY 1
ORDER BY credits DESC;

-- Top 10 slowest queries: candidates for tuning
SELECT query_id, warehouse_name, warehouse_size,
       ROUND(total_elapsed_time / 1000, 1)          AS seconds,
       partitions_scanned, partitions_total,
       bytes_spilled_to_local_storage, bytes_spilled_to_remote_storage,
       LEFT(query_text, 80)                         AS query_start
FROM SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY
WHERE start_time >= DATEADD(DAY, -7, CURRENT_TIMESTAMP())
  AND warehouse_name LIKE 'SNOWMART%'
ORDER BY total_elapsed_time DESC
LIMIT 10;

-- Warning signs:
--   * partitions_scanned close to partitions_total on big tables -> no pruning (filter/clustering)
--   * bytes_spilled_to_remote_storage > 0 -> warehouse too small for the query (memory)
SELECT COUNT_IF(bytes_spilled_to_remote_storage > 0)                       AS queries_spilling_remote,
       COUNT_IF(partitions_total > 100 AND partitions_scanned = partitions_total) AS full_scans_large_tables
FROM SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY
WHERE start_time >= DATEADD(DAY, -7, CURRENT_TIMESTAMP());

-- Resource monitor status from POC 01
SHOW RESOURCE MONITORS LIKE 'SNOWMART%';
