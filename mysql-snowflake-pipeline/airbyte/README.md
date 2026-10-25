# Airbyte connection: MySQL → Snowflake

The extract/load step is configured in Airbyte, not written as custom code. These are the
settings the dbt project expects. Credentials go into Airbyte's secret storage, never this repo.

## Source: MySQL

| Setting | Value |
|---|---|
| Connector | MySQL (source) |
| Host / port | `localhost` / `3306` (from `docker-compose.yml`) |
| Database | `shop` |
| User | `airbyte` (replication grants in [`mysql/init/01_schema.sql`](../mysql/init/01_schema.sql)) |
| Update method | **Read changes using binary log (CDC)**. The server runs with `binlog_format=ROW`, `binlog_row_image=FULL` |
| SSL mode | `required` outside local development |

## Destination: Snowflake

| Setting | Value |
|---|---|
| Connector | Snowflake (destination) |
| Warehouse / database / schema | `LOAD_WH` / `ORDERS_DB` / `RAW` |
| Role / user | `LOADER` / `AIRBYTE_SVC` (from [`snowflake/setup.sql`](../snowflake/setup.sql)) |
| Authentication | Key pair |

## Connection

| Stream | Sync mode | Cursor | Primary key |
|---|---|---|---|
| `customers` | Incremental, append + deduped | CDC | `customer_id` |
| `products` | Incremental, append + deduped | CDC | `product_id` |
| `orders` | Incremental, append + deduped | CDC | `order_id` |
| `order_items` | Incremental, append + deduped | CDC | `order_item_id` |

- **Schedule:** every 1 hour, then trigger `dbt build --target prod` (see the main README, "Orchestration").
- **Schema changes:** "Propagate column changes only", so a new source column doesn't break the sync. Dropped or renamed columns pause the connection for review.
- **Metadata columns** added by Airbyte, which staging relies on: `_airbyte_raw_id`, `_airbyte_extracted_at`.

## Why the staging layer de-duplicates anyway

Airbyte's deduped mode already keeps one row per key in the final table. Staging still applies
`latest_record()` (latest `updated_at`, then latest `_airbyte_extracted_at`) so the models stay correct if a
stream is switched to append-only, a sync is replayed, or data is backfilled by hand.
