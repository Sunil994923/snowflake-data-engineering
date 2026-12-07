# mysql-snowflake-pipeline

[![CI](https://github.com/Sunil994923/snowflake-data-engineering/actions/workflows/mysql-snowflake-pipeline.yml/badge.svg)](https://github.com/Sunil994923/snowflake-data-engineering/actions/workflows/mysql-snowflake-pipeline.yml)
![Airbyte](https://img.shields.io/badge/Airbyte-CDC-615EFF?style=flat-square&logo=airbyte&logoColor=white)
![Snowflake](https://img.shields.io/badge/Snowflake-warehouse-29B5E8?style=flat-square&logo=snowflake&logoColor=white)
![dbt](https://img.shields.io/badge/dbt-1.12-FF694B?style=flat-square&logo=dbt&logoColor=white)
![MySQL](https://img.shields.io/badge/MySQL-8.4-4479A1?style=flat-square&logo=mysql&logoColor=white)

An ELT pipeline that replicates an e-commerce MySQL database into Snowflake with **Airbyte CDC**, then models it with **dbt** into analytics tables. **31 automated data-quality checks** run on every build.

The same dbt project runs against **DuckDB in CI**, so every change is built and tested end to end without cloud credentials.

## Architecture

```mermaid
flowchart LR
    subgraph Source
        M[(MySQL 8.4<br/>shop DB<br/>binlog ROW)]
    end
    subgraph Load
        A[Airbyte<br/>CDC, incremental<br/>append + dedupe]
    end
    subgraph Snowflake
        R[(RAW<br/>Airbyte-owned)]
        S[STAGING<br/>dbt views]
        AN[(ANALYTICS<br/>dbt marts)]
    end
    M -->|binlog| A -->|LOADER role| R
    R -->|TRANSFORMER role| S --> AN
    AN -->|REPORTER role| BI[BI / analysts]
    T{{dbt tests<br/>31 checks}} -.-> S & AN
```

| Layer | Contents | Owner |
|---|---|---|
| `RAW` | Exact copy of source tables plus `_airbyte_*` metadata | Airbyte (`LOADER` role) |
| `STAGING` | Typed, renamed, **de-duplicated** views (latest CDC version per key) | dbt (`TRANSFORMER`) |
| `ANALYTICS` | `fct_orders`, `dim_customers`, `daily_revenue` | dbt (`TRANSFORMER`), read by `REPORTER` |

## Data model

```mermaid
erDiagram
    dim_customers ||--o{ fct_orders : places
    fct_orders }o--|| daily_revenue : "aggregated into"
    dim_customers {
        int customer_id PK
        string country_code
        int order_count
        decimal lifetime_revenue
        string customer_segment
    }
    fct_orders {
        int order_id PK
        int customer_id FK
        string status
        date order_date
        int item_count
        decimal order_amount
        bool is_revenue
    }
    daily_revenue {
        date order_date PK
        string currency PK
        int orders
        decimal revenue
        decimal average_order_value
    }
```

## Data-quality checks

`dbt build` runs every model and its tests in dependency order. A failing test stops the models that depend on it.

| Check | Type | Catches |
|---|---|---|
| `unique` / `not_null` on every key | Generic | Duplicate or missing records after CDC de-duplication |
| `relationships` (orders → customers, items → orders/products) | Generic | Orphaned rows and broken foreign keys |
| `accepted_values` (status, country, segment) | Generic | New source enum values that nobody has handled |
| `unique_combination` (`daily_revenue`) | Custom generic | Grain violations in aggregates |
| `assert_order_amounts_reconcile` | Singular | Revenue created or lost between the line and order level |
| `assert_no_negative_amounts` | Singular | Invalid quantities or prices |
| `assert_orders_not_in_future` | Singular | Clock skew or corrupt timestamps |

CI publishes the results as a Markdown report in the job summary ([`pipeline/quality_report.py`](pipeline/quality_report.py)).

**The checks are themselves tested:** [`tests/test_pipeline.py`](tests/test_pipeline.py) injects a negative quantity and an orphaned order line, then asserts that the right checks fail.

## Run locally (no cloud account needed)

```bash
python -m venv .venv && source .venv/bin/activate        # Windows: .venv\Scripts\activate
pip install -r requirements.txt

python -m pipeline.load_raw                # sample Airbyte-shaped data -> warehouse.duckdb (raw schema)
cd dbt && dbt build --profiles-dir . && cd ..
python -m pipeline.quality_report          # Markdown data-quality summary
pytest                                     # pipeline + bad-data detection tests
```

Sample data is generated deterministically by [`scripts/generate_sample_data.py`](scripts/generate_sample_data.py): 50 customers, 20 products, 300 orders and 773 order lines. It includes 37 CDC update rows, so the 337 raw order rows collapse to 300 orders in staging.

## Run against MySQL + Airbyte + Snowflake

1. **Source:** `docker compose up -d` starts MySQL with binlog enabled and creates the schema and a replication user. Load the sample data with `pip install pymysql && python scripts/seed_mysql.py`.
2. **Snowflake:** run [`snowflake/setup.sql`](snowflake/setup.sql). It creates warehouses, the `RAW`/`STAGING`/`ANALYTICS` schemas, and least-privilege `LOADER`/`TRANSFORMER`/`REPORTER` roles with key-pair service users.
3. **Airbyte:** create the MySQL → Snowflake connection using [`airbyte/README.md`](airbyte/README.md) (CDC, incremental append + dedupe).
4. **Transform:**
   ```bash
   pip install -r requirements-snowflake.txt
   export DBT_TARGET=prod SNOWFLAKE_ACCOUNT=... SNOWFLAKE_USER=DBT_SVC SNOWFLAKE_PRIVATE_KEY_PATH=...
   cd dbt && dbt build --profiles-dir .
   ```

**What CI verifies:**
- the MySQL schema and seed, on a real MySQL 8.4 service container
- every dbt model and data-quality test, on DuckDB
- the Python tooling

The Snowflake and Airbyte steps need your own accounts. Their configuration is in this repo, but CI doesn't run it.

## Orchestration

The intended production schedule: Airbyte syncs hourly, and a successful sync triggers `dbt build --target prod`. If any test fails, the marts aren't refreshed and the team is alerted. Airflow, Dagster or Airbyte's webhook-to-CI trigger all work. That piece isn't included yet.

## Project structure

```
airbyte/        connection specification (source, destination, streams, sync modes)
data/raw/       Airbyte-shaped sample extracts (generated)
dbt/
  models/staging/   typed + de-duplicated views, source definitions, column tests
  models/marts/     fct_orders, dim_customers, daily_revenue
  macros/           latest_record() CDC dedupe, schema naming, unique_combination test
  tests/            singular data-quality tests
mysql/init/     source schema with constraints and the replication user
pipeline/       local raw loader and data-quality report
snowflake/      warehouse, schemas, roles and service users
tests/          pytest suite
```

## Next steps

- Incremental `fct_orders` materialization (merge on `order_id`) for large volumes
- Source freshness SLAs on `_airbyte_extracted_at` in production
- Orchestration with Dagster, with alerting on test failures

## License

[MIT](LICENSE)
