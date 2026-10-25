# ❄️ Snowflake hands-on POCs: SnowMart retail analytics

![Snowflake](https://img.shields.io/badge/Snowflake-SQL-29B5E8?style=flat-square&logo=snowflake&logoColor=white)
![POCs](https://img.shields.io/badge/POCs-8-0F766E?style=flat-square)
![Level](https://img.shields.io/badge/Level-Beginner%20→%20Intermediate-6366F1?style=flat-square)

Eight practical proofs of concept that cover the core of the Snowflake platform, all built around one realistic scenario: **SnowMart**, a retailer moving its analytics to Snowflake.

Each POC is a self-contained lesson with a business problem, concepts in plain English, step-by-step SQL, **expected output verified against an independent engine**, common errors, and interview questions.

## The POCs

| # | POC | Snowflake features | Status |
|---|---|---|---|
| 01 | [Foundations: warehouses, RBAC and cost guardrails](pocs/01-foundations-warehouses-rbac/) | Virtual warehouses, auto-suspend, resource monitors, role hierarchy, future grants | ⬜ To do |
| 02 | [Bulk loading: stages and COPY INTO](pocs/02-data-loading-stages-copy/) | Internal stages, file formats, `INFER_SCHEMA`, `COPY INTO`, `VALIDATION_MODE`, `ON_ERROR`, `COPY_HISTORY` | ⬜ To do |
| 03 | [Semi-structured JSON](pocs/03-semi-structured-json/) | `VARIANT`, path notation, `LATERAL FLATTEN`, schema evolution | ⬜ To do |
| 04 | [CDC with Streams and Tasks (SCD Type 2)](pocs/04-cdc-streams-tasks-scd2/) | Streams, tasks, task graphs, `MERGE`, SCD2 | ⬜ To do |
| 05 | [Time Travel and zero-copy cloning](pocs/05-time-travel-zero-copy-cloning/) | `AT`/`BEFORE`, `UNDROP`, `SWAP WITH`, database clones | ⬜ To do |
| 06 | [Data governance: masking and row access](pocs/06-data-governance-masking-row-access/) | Tags, dynamic data masking, row access policies | ⬜ To do |
| 07 | [Performance and cost optimization](pocs/07-performance-and-cost-optimization/) | Pruning, clustering depth, caching, Query Profile, `ACCOUNT_USAGE` | ⬜ To do |
| 08 | [Dynamic tables pipeline](pocs/08-dynamic-tables-pipeline/) | Dynamic tables, `TARGET_LAG`, incremental refresh | ⬜ To do |

*Update a row's status to ✅ (with the date) as you complete each POC and add your results.*

## Architecture

```mermaid
flowchart LR
    subgraph Sources
      CSV[Order / customer / product CSVs]
      JSON[Clickstream JSON]
    end
    subgraph SNOWMART["SNOWMART database"]
      direction LR
      STG[(@SNOWMART_STAGE)] --> RAW[(RAW)]
      RAW -->|views · streams + tasks · dynamic tables| STAGING[(STAGING)]
      STAGING --> ANALYTICS[(ANALYTICS)]
      GOV[GOVERNANCE<br/>tags · masking · row access]
    end
    CSV & JSON -->|upload| STG
    GOV -.protects.-> ANALYTICS
    ANALYTICS --> BI[Analysts · BI]
    WH[[3 X-Small warehouses<br/>+ resource monitor]] -.compute.-> SNOWMART
```

| Layer | Holds | Built in |
|---|---|---|
| `RAW` | Files loaded as received, with audit columns | POC 02, 03 |
| `STAGING` | Typed views, SCD2 dimension, enriched dynamic table | POC 03, 04, 08 |
| `ANALYTICS` | Customer 360, revenue marts | POC 06, 08 |
| `GOVERNANCE` | Tags, masking and row access policies | POC 06 |

**Roles:** `SNOWMART_ANALYST` → `SNOWMART_ENGINEER` → `SNOWMART_ADMIN` → `SYSADMIN`, plus regional `ANALYST_NORTH` / `ANALYST_SOUTH`.

## Dataset

A deterministic, generated retail dataset ([`scripts/generate_data.py`](scripts/generate_data.py)):

| File | Rows | Used for |
|---|---|---|
| `data/customers.csv` | 200 | Dimensions, PII masking, SCD2 |
| `data/products.csv` | 30 | Product dimension (5 categories) |
| `data/orders/orders_2026_0[1-6].csv` | 2,035 | Fact data; multi-file loading |
| `data/bad/orders_with_errors.csv` | 5 (3 bad) | Error handling |
| `data/events/clickstream_2026_06.json` | 500 | Nested JSON |

POC 07 also uses Snowflake's built-in `SNOWFLAKE_SAMPLE_DATA.TPCH_SF10` (60M rows).

**How the expected outputs are verified:** [`scripts/expected_outputs.py`](scripts/expected_outputs.py) recomputes every result table with DuckDB from the same files. A Snowflake run must match exactly.

## How to use this repository

1. [Set up a free Snowflake trial](docs/00-getting-started.md). It takes 15 minutes.
2. Work through the POCs in order. Each README walks you through it step by step.
3. Compare your results with the "Expected output" section, then fill in "My results".
4. Review [interview prep](docs/interview-prep.md), where every answer links to the POC where you did it.
5. When you're finished, run [`pocs/01-…/sql/99_cleanup.sql`](pocs/01-foundations-warehouses-rbac/sql/99_cleanup.sql).

**Cost:** X-Small warehouses with 60-second auto-suspend and a 10-credit resource monitor. The whole lab uses well under 2 credits.

## Repository structure

```
snowflake-pocs/
├── data/                       sample dataset (CSV, JSON)
├── docs/
│   ├── 00-getting-started.md   trial setup, Snowsight tour, running scripts
│   └── interview-prep.md       Q&A mapped to each POC
├── pocs/
│   └── NN-topic/
│       ├── README.md           the lesson: scenario, concepts, steps, expected output, interview Qs
│       └── sql/                numbered scripts, run in order
└── scripts/
    ├── generate_data.py        regenerates the dataset
    └── expected_outputs.py     independently computes every expected result
```

## Skills demonstrated

`Snowflake architecture` · `virtual warehouses` · `RBAC & least privilege` · `resource monitors` · `stages & COPY INTO` · `semi-structured data (VARIANT, FLATTEN)` · `streams & tasks (CDC)` · `SCD Type 2` · `Time Travel` · `zero-copy cloning` · `dynamic data masking` · `row access policies` · `object tagging` · `micro-partition pruning & clustering` · `caching` · `cost monitoring` · `dynamic tables`
