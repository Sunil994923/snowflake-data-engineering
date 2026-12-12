# Learning Roadmap: snowflake-data-engineering

This guide tells you **exactly what to open, in what order, and what to do with it** so you can learn this repository from zero and explain it confidently in an interview.

Follow the stages in order. Each stage has: **Before you start** (prerequisites), **Open these files, in this order**, **What to understand**, **Hands-on tasks**, and a **Milestone** checklist. Don't move on until every box is ticked.

Estimated total time: 4–5 weeks at 1–2 hours a day.

> **Plan your Snowflake trial.** The Snowflake free trial lasts **30 days**. That's why the free, local stages (1–3) come first. Activate the trial only when you start Stage 4, then finish Stages 4–7 inside those 30 days.

---

## 0. The big picture (read this first)

This repository is about **data engineering**: copying data out of the database an application uses, into a **data warehouse** built for analysis, and turning it into clean, trusted tables that answer business questions.

```
snowflake-data-engineering/
├── mysql-snowflake-pipeline/   ← a complete pipeline: MySQL → Airbyte → Snowflake → dbt   ★ flagship
│   (runs fully on your laptop with DuckDB instead of Snowflake, no account needed)
├── snowflake-pocs/             ← 8 guided labs that teach the Snowflake platform feature by feature
├── .github/workflows/          ← CI: GitHub builds and tests both projects on every push
├── README.md                   ← index
└── MIGRATION.md                ← how the repo was assembled (skip)
```

Both projects use the same fictional shop, **SnowMart**: customers, products, orders, order items.

### The end-to-end flow (the flagship pipeline)

```mermaid
flowchart LR
    subgraph SRC["Source — application database"]
        M[("MySQL 8.4 'shop'<br/>customers · products<br/>orders · order_items<br/>binlog in ROW format")]
    end
    subgraph LOAD["Extract + Load"]
        A["Airbyte<br/>CDC: reads the binlog,<br/>sends only changes<br/>incremental append + dedupe"]
    end
    subgraph SF["Snowflake (DuckDB locally / in CI)"]
        R[("RAW<br/>exact copy + _airbyte_* columns")]
        S["STAGING<br/>dbt views: typed, renamed,<br/>de-duplicated"]
        AN[("ANALYTICS<br/>fct_orders · dim_customers<br/>daily_revenue")]
    end
    BI([BI / analysts])
    T{{"31 dbt data-quality tests"}}

    M -->|binlog| A
    A -->|LOADER role · LOAD_WH| R
    R -->|"dbt — TRANSFORMER role · TRANSFORM_WH"| S
    S -->|dbt| AN
    AN -->|REPORTER role| BI
    T -.->|check| S
    T -.->|check| AN
```

> **Viewing the diagrams:** the `mermaid` blocks render as pictures on GitHub. In VS Code, install the *Markdown Preview Mermaid Support* extension, then open the preview with `Ctrl+Shift+V`.

**ELT, not ETL:** the data is **E**xtracted and **L**oaded first (raw, unchanged), and **T**ransformed *inside* the warehouse with SQL (dbt). That's the modern approach because warehouses are fast and cheap to compute in.

### Words you must know

| Word | Simple meaning |
|---|---|
| **OLTP vs OLAP** | OLTP = the app's database (many small writes, MySQL). OLAP = the analytics warehouse (big reads, Snowflake) |
| **Data warehouse** | A database designed for analysis over large amounts of history |
| **CDC (Change Data Capture)** | Instead of copying the whole table each time, read the database's change log (MySQL **binlog**) and send only inserts/updates/deletes |
| **Airbyte** | A tool that copies data from a source to a destination (here MySQL → Snowflake) |
| **dbt** | A tool where each table is one `SELECT` statement in a `.sql` file; dbt runs them in the right order and tests the results |
| **Staging / marts** | Staging = cleaned copies of source tables. Marts = business-ready tables for reports |
| **Fact / dimension** | Fact = events with numbers (orders, amounts). Dimension = descriptive things (customers) |
| **Grain** | What one row means, e.g. "one row per order" or "one row per day per currency" |
| **Warehouse (Snowflake)** | Confusingly, in Snowflake a "warehouse" is the **compute** (the engine that runs queries), billed per second |
| **RBAC** | Role-based access control: permissions are given to roles, roles are given to users |

---

## Stage 1: Orientation and SQL warm-up (2–3 days)

**Before you start:** basic SQL: `SELECT`, `WHERE`, `JOIN`, `GROUP BY`. If you're unsure, do the SQL stage in your engineering-portfolio roadmap first.

**Open these files, in this order:**
1. [README.md](README.md): the two projects.
2. [mysql-snowflake-pipeline/README.md](mysql-snowflake-pipeline/README.md): read the **Architecture**, **Data model** and **Data-quality checks** sections only.
3. [mysql-snowflake-pipeline/mysql/init/01_schema.sql](mysql-snowflake-pipeline/mysql/init/01_schema.sql): the source tables. Draw them on paper with arrows for foreign keys.

**What to understand:** where data starts (MySQL), where it ends (`ANALYTICS` schema), and the three layers in between.

**Hands-on:**
- Draw the end-to-end flow above from memory.
- For each of `fct_orders`, `dim_customers`, `daily_revenue`, write its **grain** in one sentence.

**Milestone:**
- [ ] I can explain ELT vs ETL.
- [ ] I can name the 3 layers (RAW, STAGING, ANALYTICS) and who owns each.

---

## Stage 2: Run the pipeline locally with DuckDB (1 week, no cloud needed)

The same dbt project runs on **DuckDB** (a small database inside a file) when you don't have Snowflake. This lets you learn dbt for free.

**Before you start:** Python 3.11+, a virtual environment, basic command line.

### 2.1 Run it first, then read it

```powershell
cd mysql-snowflake-pipeline
python -m venv .venv; .venv\Scripts\activate
pip install -r requirements.txt
python -m pipeline.load_raw                  # sample data → warehouse.duckdb (raw schema)
cd dbt; dbt build --profiles-dir .; cd ..    # build all models + run all tests
python -m pipeline.quality_report            # Markdown summary of the checks
pytest                                       # proves the checks catch bad data
```

### 2.2 Architecture of the local run, and the dbt lineage

```mermaid
flowchart LR
    GEN["scripts/generate_sample_data.py<br/>50 customers · 20 products<br/>300 orders + 37 CDC updates"] --> FILES[(data/raw/<br/>Airbyte-shaped files)]
    FILES --> LR["pipeline/load_raw.py<br/>pretends to be Airbyte"]
    LR --> RAW

    subgraph DUCK["warehouse.duckdb  (profiles.yml target: dev)"]
        subgraph RAW["raw schema — sources (_sources.yml)"]
            r1[(customers)]
            r2[(products)]
            r3[(orders)]
            r4[(order_items)]
        end
        subgraph STG["staging — views, latest_record() dedupe"]
            s1[stg_customers]
            s2[stg_products]
            s3[stg_orders]
            s4[stg_order_items]
        end
        subgraph MART["analytics — marts"]
            f[fct_orders]
            d[dim_customers]
            dr[daily_revenue]
        end
    end
    r1 --> s1
    r2 --> s2
    r3 --> s3
    r4 --> s4
    s3 --> f
    s4 --> f
    f --> d
    s1 --> d
    f --> dr
    MART --> QR["pipeline/quality_report.py<br/>Markdown report"]
    PT["tests/test_pipeline.py<br/>injects bad rows, expects tests to fail"] -.-> DUCK
```
Every arrow between models is a `{{ ref() }}` or `{{ source() }}` call. `stg_products` is built and tested but not used by any mart yet.

### 2.3 Files, in this order

| # | File | What to understand |
|---|---|---|
| 1 | `scripts/generate_sample_data.py` | Makes 50 customers, 20 products, 300 orders, 773 lines, **plus 37 CDC update rows**. Same output every run (deterministic) |
| 2 | `pipeline/load_raw.py` | Loads that data into DuckDB in the **same shape Airbyte would** (with `_airbyte_extracted_at`). It *pretends to be Airbyte* |
| 3 | `dbt/dbt_project.yml` | Project config: which folders are models, how they're materialised (view vs table) |
| 4 | `dbt/profiles.yml` | **Two targets:** `dev` = DuckDB, `prod` = Snowflake. Chosen with `DBT_TARGET`. Same SQL, two databases |
| 5 | `dbt/models/staging/_sources.yml` | Declares the RAW tables so models can use `{{ source('raw', 'orders') }}` |
| 6 | `dbt/macros/latest_record.sql` | **Key idea.** CDC sends the same order several times (each update). This keeps only the newest version per key with `row_number() … = 1` |
| 7 | `dbt/models/staging/stg_orders.sql` | Casts types, lowercases status, then calls `latest_record('order_id')`. 337 raw rows → 300 orders |
| 8 | `stg_customers.sql`, `stg_products.sql`, `stg_order_items.sql` | Same pattern for the other tables |
| 9 | `dbt/models/staging/_staging.yml` | Column tests: `unique`, `not_null`, `relationships`, `accepted_values` |
| 10 | `dbt/models/marts/fct_orders.sql` | One row per order: joins orders to summed lines, adds `is_revenue` |
| 11 | `dbt/models/marts/dim_customers.sql` | One row per customer: order count, lifetime revenue, segment |
| 12 | `dbt/models/marts/daily_revenue.sql` | One row per day per currency |
| 13 | `dbt/models/marts/_marts.yml` | Tests and docs for the marts |
| 14 | `dbt/macros/test_unique_combination.sql` | A custom reusable test (grain check for `daily_revenue`) |
| 15 | `dbt/tests/*.sql` | 3 "singular" tests. Each is a query that must return **zero rows** to pass |
| 16 | `dbt/macros/generate_schema_name.sql` | Makes models land in `staging` / `analytics` schemas exactly |
| 17 | `pipeline/quality_report.py` | Turns dbt's results into a Markdown report (used in CI) |
| 18 | `tests/test_pipeline.py` | **Tests the tests:** injects a negative quantity and an orphan line, then checks that the right dbt tests fail |
| 19 | `.github/workflows/ci.yml` | What CI runs on every push |

**What `{{ ref('stg_orders') }}` means:** "use the model `stg_orders`". dbt reads all the `ref()`s, builds a dependency graph, and runs models in the right order.

### 2.4 Hands-on

- Run `dbt docs generate --profiles-dir .` then `dbt docs serve --profiles-dir .` and open the **lineage graph**. Follow `raw.orders` → `stg_orders` → `fct_orders` → `daily_revenue`.
- Open `warehouse.duckdb` in DBeaver. Count rows in `raw.orders` (337) and `staging.stg_orders` (300). Explain the difference.
- Remove the `{{ latest_record('order_id') }}` line from `stg_orders.sql` and run `dbt build`. Which test fails? Put it back.
- Write a new singular test `dbt/tests/assert_customers_have_country.sql`.
- Add a new mart `top_products.sql` (revenue per product) with a `unique` test on `product_id`.

**Milestone:**
- [ ] `dbt build` passes and I can read its output.
- [ ] I can explain why CDC creates duplicates and exactly how `latest_record` removes them.
- [ ] I can explain the difference between a generic test and a singular test.
- [ ] I added one model and one test myself.

---

## Stage 3: Snowflake concepts before you touch Snowflake (1–2 days)

**Open these files, in this order:**
1. [snowflake-pocs/README.md](snowflake-pocs/README.md): the 8 labs and what each teaches.
2. [snowflake-pocs/docs/interview-prep.md](snowflake-pocs/docs/interview-prep.md): read it now **as a preview**. You won't understand everything yet; that's fine. Re-read it at the end.

**Learn these Snowflake ideas** (10 minutes each on the Snowflake docs):
- Storage and compute are separate; you pay for compute (warehouses) per second.
- Database → schema → table.
- Micro-partitions (Snowflake splits tables into small files automatically).
- Roles and privileges.

**Milestone:**
- [ ] I can explain "separation of storage and compute" and why it matters for cost.

---

## Stage 4: Snowflake labs 01–03, the platform basics (1 week, trial starts here)

**Before you start:** follow [snowflake-pocs/docs/00-getting-started.md](snowflake-pocs/docs/00-getting-started.md) exactly. Choose **Enterprise** edition (lab 06 needs it). Learn to run **one statement at a time** with Ctrl+Enter.

For each lab: read its `README.md` first, then run the `sql/` files **in number order**, one statement at a time, and compare with the expected results in the README.

### Lab 01: Warehouses and RBAC (`pocs/01-foundations-warehouses-rbac/`)
`01_warehouses_and_monitor.sql` → `02_roles_and_hierarchy.sql` → `03_database_schemas_grants.sql` → `04_verify_least_privilege.sql` (some statements are **meant to fail**: that proves the permissions work) → `99_cleanup.sql` (only at the very end of the course).
- **Concepts:** X-Small warehouse, auto-suspend, resource monitor (cost safety), role hierarchy, least privilege.
- **Architecture:** roles inherit downwards; each role gets only what it needs:

```mermaid
flowchart TB
    SYS[SYSADMIN] --> ADM["SNOWMART_ADMIN<br/>owns databases + governance"]
    ADM --> ENG["SNOWMART_ENGINEER<br/>loads + transforms"]
    ENG --> ANA["SNOWMART_ANALYST<br/>reads ANALYTICS only"]
    subgraph WH["Warehouses (compute) — X-Small, 60 s auto-suspend"]
        W1[SNOWMART_LOAD_WH]
        W2[SNOWMART_TRANSFORM_WH]
        W3[SNOWMART_ANALYTICS_WH]
    end
    RM{{"Resource monitor<br/>suspends at the credit limit"}} -.-> WH
    ENG -.->|USAGE, OPERATE| W1
    ENG -.->|USAGE, OPERATE| W2
    ANA -.->|USAGE| W3
```
- **Exercise:** redraw this from memory, then run `04_verify_least_privilege.sql` and explain each failure.

### Lab 02: Loading files (`pocs/02-data-loading-stages-copy/`)
`01_file_formats_and_stage.sql` → `02_query_staged_files.sql` → `03_create_tables_and_copy.sql` → `04_error_handling.sql` → `05_validate_load.sql`. Data comes from `snowflake-pocs/data/` (`customers.csv`, `products.csv`, `orders/`, `bad/orders_with_errors.csv`).
- **Concepts:** stage (a place for files), file format, `COPY INTO`, `ON_ERROR`, load validation.

```mermaid
flowchart LR
    CSV[("snowflake-pocs/data/<br/>customers.csv · products.csv<br/>orders/*.csv · bad/")] -->|PUT / Snowsight upload| ST[("SNOWMART_STAGE<br/>internal stage")]
    FF["File formats<br/>CSV_FORMAT · CSV_HEADER_FORMAT · JSON_FORMAT"] -.-> ST
    ST -->|"query files before loading<br/>SELECT $1, $2 FROM @stage"| PEEK[02_query_staged_files.sql]
    ST -->|"COPY INTO (ON_ERROR rules)"| T[("RAW tables<br/>CUSTOMERS · PRODUCTS · ORDERS")]
    ST -->|bad rows| ERR["rejected rows<br/>VALIDATE() / load history"]
```
- **Exercise:** load the bad file and explain each of the 3 errors.

### Lab 03: JSON (`pocs/03-semi-structured-json/`)
`01_load_json.sql` → `02_query_variant.sql` → `03_flatten_arrays.sql` → `04_staging_models.sql`. Data: `data/events/clickstream_2026_06.json`.
- **Concepts:** `VARIANT` column, `:` path syntax, `FLATTEN` for arrays.
- **Exercise:** write a query that counts events per event type per day.

**Milestone:**
- [ ] I can create a warehouse, a role and a grant from memory.
- [ ] I can load a CSV with `COPY INTO` and explain what happens to bad rows.
- [ ] I can query nested JSON with `FLATTEN`.

---

## Stage 5: CDC and history inside Snowflake, lab 04 (3–4 days)

**Folder:** `snowflake-pocs/pocs/04-cdc-streams-tasks-scd2/`

This is the Snowflake-native version of what Airbyte + `latest_record` did in Stage 2. **Connect the two in your head.**

`01_source_stream_and_dimension.sql` → `02_tasks.sql` → `03_simulate_changes.sql` → `04_verify_scd2.sql`

- **Stream:** remembers which rows changed in a table since you last read it.
- **Task:** a scheduled SQL job (like cron inside Snowflake).
- **SCD Type 2:** when a customer changes their address, keep the **old row** (with end date) and add a **new row**, so history is never lost.

**Architecture** (object names from the lab's SQL):

```mermaid
flowchart LR
    SRC[("RAW.CRM_CUSTOMERS<br/>source table")] -->|"tracks changes"| STRM[["RAW.CRM_CUSTOMERS_STREAM"]]
    SIM["03_simulate_changes.sql<br/>INSERT / UPDATE / DELETE"] --> SRC
    STRM --> T1{{"TASK_APPLY_CUSTOMER_CDC<br/>every 1 minute,<br/>only WHEN stream has data"}}
    T1 -->|MERGE: close old row,<br/>insert new version| DIM[("STAGING.DIM_CUSTOMER_SCD2<br/>valid_from · valid_to · is_current")]
    T1 -->|AFTER| T2{{TASK_LOG_SCD2_STATS}}
    T2 --> LOG[(STAGING.SCD2_RUN_LOG)]
```
Reading the stream inside the `MERGE` **consumes** it, so the next run only sees newer changes.

**Hands-on:** run `03_simulate_changes.sql`, wait for the task, then find one customer's full history. **Suspend the task when finished** (the README reminds you).

**Milestone:**
- [ ] I can explain SCD Type 1 vs Type 2 with an example.
- [ ] I can compare: Airbyte CDC + dbt dedupe (Stage 2) vs Stream + Task (lab 04).

---

## Stage 6: Labs 05–08, the advanced platform features (1 week)

| Lab | Files in order | Interview concept |
|---|---|---|
| **05** Time Travel & cloning | `01_time_travel_recovery.sql` → `02_undrop.sql` → `03_zero_copy_clone_dev_env.sql` | Recover deleted data with `AT(OFFSET => …)`, `UNDROP`, make a dev copy of prod instantly at zero storage cost |
| **06** Governance | `01_build_customer_360.sql` → `02_tags_and_masking.sql` → `03_row_access_policy.sql` → `04_test_as_each_role.sql` | Mask emails/phones by role; each region manager sees only their rows |
| **07** Performance & cost | `01_setup.sql` → `02_caching_layers.sql` → `03_pruning_and_clustering.sql` → `04_cost_monitoring.sql` | 3 cache layers, partition pruning, clustering keys, reading the **Query Profile** |
| **08** Dynamic tables | `01_dynamic_table_pipeline.sql` → `02_query_and_new_data.sql` | Declarative pipeline: you write the `SELECT`, Snowflake keeps it fresh (`TARGET_LAG`) |

**Lab 08 architecture: a declarative pipeline**

```mermaid
flowchart LR
    SRC[("RAW.ORDERS_LIVE")] --> E["STAGING.DT_ORDERS_ENRICHED<br/>TARGET_LAG = DOWNSTREAM"]
    E --> C["ANALYTICS.DT_CATEGORY_REVENUE<br/>TARGET_LAG = 1 hour"]
    E --> L["ANALYTICS.DT_CUSTOMER_LTV<br/>TARGET_LAG = 1 hour"]
    E --> D["ANALYTICS.DT_DAILY_REVENUE"]
```
`DOWNSTREAM` means "refresh only as often as the tables that read from me need". You never write a task or a `MERGE`; Snowflake schedules the refreshes.

**Three ways to build the same pipeline (compare them in interviews):**

```mermaid
flowchart TB
    Q{"Need: keep transformed tables up to date"}
    Q --> A["dbt (Stage 2)<br/>SQL files + tests + lineage<br/>runs when an orchestrator calls dbt build"]
    Q --> B["Streams + Tasks (lab 04)<br/>you write MERGE logic<br/>full control, e.g. SCD2"]
    Q --> C["Dynamic tables (lab 08)<br/>you write SELECT only<br/>Snowflake refreshes to TARGET_LAG"]
```

**Hands-on:**
- Lab 05: delete rows "by accident", then recover them.
- Lab 06: run the same `SELECT` as 3 roles and screenshot the differences.
- Lab 07: run a query twice and explain why the second is instant (result cache).
- Lab 08: compare dynamic tables with dbt (Stage 2) and Streams + Tasks (lab 04). When would you choose each?

**Milestone:**
- [ ] I can explain Time Travel, zero-copy clone, masking policy, row access policy, pruning, and dynamic tables, each in two sentences.
- [ ] All tasks and dynamic tables are **suspended** (no surprise cost).

---

## Stage 7: The full pipeline on real services (3–4 days)

Now run Stage 2's pipeline for real: **MySQL in Docker → Airbyte → Snowflake → dbt on Snowflake**.

**Before you start:** Docker Desktop; Stages 2 and 4 complete; an Airbyte instance (Airbyte Cloud trial or local `abctl`).

**Architecture: who connects to what, with which identity** (from `snowflake/setup.sql` and `mysql/init/01_schema.sql`):

```mermaid
flowchart LR
    subgraph DOCKER["docker compose"]
        MY[("MySQL 8.4<br/>binlog ROW")]
    end
    SEED["scripts/seed_mysql.py"] --> MY
    MY -->|"replication user 'airbyte'<br/>(least privilege)"| AB[Airbyte connection<br/>airbyte/README.md]
    AB -->|"service user AIRBYTE_SVC<br/>role LOADER · LOAD_WH<br/>key-pair auth"| RAW[(RAW)]
    DBT["dbt build<br/>DBT_TARGET=prod"] -->|"service user DBT_SVC<br/>role TRANSFORMER · TRANSFORM_WH<br/>key-pair auth"| STG[STAGING]
    RAW --> STG --> AN[(ANALYTICS)]
    REP([Analysts]) -->|"role REPORTER · TRANSFORM_WH<br/>read-only on ANALYTICS"| AN
    ORCH{{"Orchestrator (planned)<br/>Airbyte sync → dbt build → alert on failure"}} -.-> AB
    ORCH -.-> DBT
```

**Open these files, in this order:**
1. `mysql-snowflake-pipeline/docker-compose.yml`: MySQL 8.4 with **binlog in ROW format** (CDC needs this).
2. `mysql-snowflake-pipeline/mysql/init/01_schema.sql`: look at the replication user at the bottom.
3. `mysql-snowflake-pipeline/scripts/seed_mysql.py`: loads the sample data into MySQL.
4. `mysql-snowflake-pipeline/snowflake/setup.sql`: warehouses, schemas, and the 3 roles `LOADER` / `TRANSFORMER` / `REPORTER` with key-pair service users.
5. `mysql-snowflake-pipeline/airbyte/README.md`: how to configure the connection (CDC, incremental append + dedupe).
6. `dbt/profiles.yml`: the `prod` target.

**Steps:**
```powershell
cd mysql-snowflake-pipeline
docker compose up -d
pip install pymysql; python scripts/seed_mysql.py
# run snowflake/setup.sql in a Snowsight worksheet
# create the Airbyte connection (airbyte/README.md), run a sync
pip install -r requirements-snowflake.txt
$env:DBT_TARGET="prod"; $env:SNOWFLAKE_ACCOUNT="..."; $env:SNOWFLAKE_USER="DBT_SVC"; $env:SNOWFLAKE_PRIVATE_KEY_PATH="..."
cd dbt; dbt build --profiles-dir .
```

**Hands-on:**
- In MySQL, `UPDATE` one order's status. Sync Airbyte again. Find both versions in `RAW` and only the newest in `STAGING`.
- Log in as `REPORTER` and confirm you can read `ANALYTICS` but **not** `RAW`.

**Milestone:**
- [ ] I made a change in MySQL and watched it flow all the way to `fct_orders`.
- [ ] I can explain why there are 3 separate roles.

---

## Final milestone: interview readiness

You're ready when you can do all of these **without looking**:

- [ ] Draw the pipeline (MySQL → Airbyte CDC → RAW → STAGING → ANALYTICS) and explain each arrow.
- [ ] Explain how CDC duplicates are removed, and why ties are broken by `_airbyte_extracted_at`.
- [ ] Explain your data-quality strategy: generic, custom and singular tests, and "tests of the tests".
- [ ] Explain how CI tests a Snowflake project **without** Snowflake (DuckDB target).
- [ ] Answer: *"How do you keep Snowflake costs under control?"*, *"How do you recover data deleted by mistake?"*, *"How do you hide PII from analysts?"*, *"Dynamic tables vs Streams + Tasks vs dbt?"*
- [ ] Name 3 next steps (incremental `fct_orders`, freshness SLAs, orchestration with Dagster/Airflow) and why each matters.
- [ ] Re-read `snowflake-pocs/docs/interview-prep.md` and answer every question in it.
