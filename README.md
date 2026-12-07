# snowflake-data-engineering

Snowflake and ELT work in one repository: guided platform labs, and a complete MySQL → Snowflake pipeline that applies them.

> **Consolidated repository.** Both folders were separate GitHub repositories until December 2026. Full commit history was kept; see [MIGRATION.md](MIGRATION.md).

| Folder | What it is | Was repo |
|---|---|---|
| [snowflake-pocs](snowflake-pocs/) | 8 guided Snowflake labs on the SnowMart retail dataset: warehouses and RBAC, `COPY INTO`, JSON/`FLATTEN`, Streams & Tasks (SCD2), Time Travel and cloning, masking and row access, performance, dynamic tables | `snowflake-pocs` |
| [mysql-snowflake-pipeline](mysql-snowflake-pipeline/) | ELT pipeline: MySQL 8.4 → Airbyte CDC → Snowflake → dbt staging/marts, 31 data-quality checks, runs end to end on DuckDB in CI | `mysql-snowflake-pipeline` |

## How they fit together

```mermaid
flowchart LR
    LABS[snowflake-pocs<br/>learn each feature] -->|RBAC, stages, layering, streams| PIPE[mysql-snowflake-pipeline<br/>apply it end to end]
    PIPE --> RAW[(RAW)] --> STG[STAGING] --> AN[(ANALYTICS)]
```

Both use the same layering (`RAW → STAGING → ANALYTICS`) and least-privilege role design. Start with the labs if Snowflake is new to you, then read the pipeline.

## Working in this repository

- Each folder is self-contained: follow its own README.
- **CI:** [.github/workflows](.github/workflows/) has one workflow per folder, triggered only when that folder changes. No Snowflake credentials are needed in CI (DuckDB stands in).
- **Cost:** the labs use X-Small warehouses with auto-suspend and a resource monitor; the pipeline's cloud steps need your own Snowflake and Airbyte accounts.

## Related repositories

- `engineering-portfolio`: the Airbyte connector POC in `projects/integration-backend-pocs` feeds the same kind of warehouse.
