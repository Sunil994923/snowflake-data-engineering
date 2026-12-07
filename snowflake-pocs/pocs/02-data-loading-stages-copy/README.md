# POC 02: Bulk data loading with stages, file formats and COPY INTO

> **Business scenario:** SnowMart's order system exports one CSV file per month, plus customer and product master files. The data team needs a repeatable load that is **traceable** (which file did this row come from?), **idempotent** (a retry never duplicates data) and **safe** (bad rows are caught, not silently loaded).

**You will learn:** internal stages · file formats · querying files before loading · `INFER_SCHEMA` · `COPY INTO` with transformations · load metadata and idempotency · `VALIDATION_MODE` · `ON_ERROR` · `VALIDATE()` · `COPY_HISTORY`

**Time:** about 45 minutes · **Prerequisites:** [POC 01](../01-foundations-warehouses-rbac/)

---

## 1. Concepts in plain words

```mermaid
flowchart LR
    F[Local CSV / JSON files] -->|Snowsight upload<br/>or PUT / snow stage copy| S[(Internal stage<br/>@SNOWMART_STAGE)]
    S -->|COPY INTO<br/>+ file format| T[(RAW tables)]
    S -. load metadata 64 days .-> T
```

| Concept | Meaning |
|---|---|
| **Stage** | A storage location Snowflake can read files from. *Internal* stages are managed by Snowflake. *External* stages point to S3, Azure Blob or GCS. |
| **File format** | Reusable parsing rules: delimiter, header, quoting, NULL markers, compression. |
| **COPY INTO** | Bulk-loads staged files into a table in parallel, using the warehouse's compute. |
| **Load metadata** | For 64 days, Snowflake remembers which files were loaded into each table. Re-running COPY skips them. That's why COPY is idempotent. |
| **COPY with transformation** | `COPY INTO t FROM (SELECT $1, $2, METADATA$FILENAME FROM @stage)`: reorder, cast or enrich columns while loading. |
| **ON_ERROR** | `ABORT_STATEMENT` (default: all or nothing), `CONTINUE` (skip bad rows), `SKIP_FILE` (skip files that have errors). |
| **VALIDATION_MODE** | Dry run: report what *would* fail without loading anything. |

**When to use what:**
- **COPY INTO** is for batch loads.
- **Snowpipe** is for continuous, file-by-file loading triggered by cloud storage events.
- **Snowpipe Streaming** is for row-level, low-latency streams, for example from Kafka.

## 2. Step-by-step

### Step 1: Create file formats and the stage

Run [`sql/01_file_formats_and_stage.sql`](sql/01_file_formats_and_stage.sql) up to the upload comment.

Why `ERROR_ON_COLUMN_COUNT_MISMATCH = TRUE`? A row with a missing column would otherwise shift values into the wrong columns. That's the worst kind of bug: data that loads but is wrong.

### Step 2: Upload the files to the stage

**Option A: Snowsight (no install).** Go to **Ingestion → Add Data → Load files into a Stage**. Choose database `SNOWMART`, schema `RAW`, stage `SNOWMART_STAGE`, type the path, select the files and click **Upload**. Repeat once per folder:

| Local files | Stage path |
|---|---|
| `data/customers.csv`, `data/products.csv` | `master` |
| `data/orders/*.csv` (6 files) | `orders` |
| `data/bad/orders_with_errors.csv` | `bad` |
| `data/events/clickstream_2026_06.json` | `events` |

**Option B: Snowflake CLI.** This is what you'd automate:
```bash
snow stage copy "data/orders/*.csv" @SNOWMART.RAW.SNOWMART_STAGE/orders/ --role SNOWMART_ENGINEER
```

**Check:** `LIST @SNOWMART_STAGE;` shows 10 files. Files uploaded with PUT or the CLI get a `.gz` suffix, because they're auto-compressed; the patterns in this POC handle both.

### Step 3: Look at the files before loading

Run [`sql/02_query_staged_files.sql`](sql/02_query_staged_files.sql). You can `SELECT` straight from a stage. Use this to profile data *before* you commit to a table design.

- **Row count per file:** 311, 346, 303, 352, 374 and 349 for January to June.
- **`INFER_SCHEMA`:** returns 8 columns with inferred types (for example `ORDER_TS` → `TIMESTAMP_NTZ`).

### Step 4: Create tables and load

Run [`sql/03_create_tables_and_copy.sql`](sql/03_create_tables_and_copy.sql) statement by statement and read each COPY result grid.

- **First orders COPY:** 6 rows, one per file, each with `status = LOADED`.
- **Second, identical COPY:** `Copy executed with 0 files processed.` This is idempotency in action.
- **Final counts:** `CUSTOMERS = 200`, `PRODUCTS = 30`, `ORDERS = 2035`.

### Step 5: Handle bad data

Run [`sql/04_error_handling.sql`](sql/04_error_handling.sql). The file has 5 rows, and 3 are deliberately broken:

| Row | Problem | Error you'll see (wording may vary slightly) |
|---|---|---|
| 200002 | quantity = `two` | `Numeric value 'two' is not recognized` |
| 200003 | date `2026-13-45` | `Timestamp '2026-13-45 09:00:00' is not recognized` |
| 200004 | only 7 columns | `Number of columns in file (7) does not match that of the corresponding table (8)…` |

- **5a, `VALIDATION_MODE = RETURN_ERRORS`:** returns those 3 errors and loads nothing.
- **5b, `ON_ERROR = CONTINUE`:** `PARTIALLY_LOADED`, with `rows_parsed = 5`, `rows_loaded = 2` and `errors_seen = 3`.
- **5c, `VALIDATE(…, JOB_ID => '_last')`:** returns the 3 rejected records. In production you'd write these to a quarantine table and alert someone.
- **5e, `COPY_HISTORY`:** shows the 6 order files with `status = Loaded`.

### Step 6: Reconcile

Run [`sql/05_validate_load.sql`](sql/05_validate_load.sql) and compare with the tables below.

## 3. Expected output

These were computed independently from the same files with [`scripts/expected_outputs.py`](../../scripts/expected_outputs.py). Your Snowflake results must match exactly.

**Rows per file**

| SOURCE_FILE | ROWS_LOADED |
|---|---|
| orders_2026_01.csv | 311 |
| orders_2026_02.csv | 346 |
| orders_2026_03.csv | 303 |
| orders_2026_04.csv | 352 |
| orders_2026_05.csv | 374 |
| orders_2026_06.csv | 349 |

*(The file name may end in `.gz` if it was uploaded with PUT or the CLI.)*

**Orders by status**

| STATUS | ORDERS | GROSS_AMOUNT |
|---|---|---|
| COMPLETED | 1485 | 24515334 |
| SHIPPED | 331 | 5078805 |
| RETURNED | 118 | 2179569 |
| CANCELLED | 101 | 1482779 |

**Monthly revenue (COMPLETED + SHIPPED)**

| ORDER_MONTH | ORDERS | REVENUE |
|---|---|---|
| 2026-01 | 283 | 4158031 |
| 2026-02 | 312 | 5049882 |
| 2026-03 | 270 | 4324335 |
| 2026-04 | 326 | 5146157 |
| 2026-05 | 327 | 5246803 |
| 2026-06 | 298 | 5668931 |

**Data-quality checks:** all four return `0`.

## 4. Common errors

| Error | Fix |
|---|---|
| `Copy executed with 0 files processed` on the *first* load | Wrong path or pattern. Run `LIST @SNOWMART_STAGE/orders/;` and check the names. |
| `SQL compilation error: invalid identifier '$9'` | The SELECT references more columns than the file has. |
| `VALIDATION_MODE does not support COPY statements that transform data` | Validation works only on plain COPY. That's why Step 5 uses a plain table. |
| Need to reload a file after fixing data | `TRUNCATE` the table (this also clears load metadata), or use `FORCE = TRUE` deliberately. |

## 5. Interview questions

1. **How does Snowflake prevent loading the same file twice?** Load metadata kept for 64 days per table, keyed by file name and checksum. `FORCE = TRUE` overrides it.
2. **ON_ERROR options and when to use each?** `ABORT_STATEMENT` for financial or critical data, `CONTINUE` plus `VALIDATE()` quarantine for high-volume tolerant feeds, `SKIP_FILE` when files are atomic units.
3. **Internal vs. external stage?** Internal stages are Snowflake-managed storage. External stages read your own S3, Blob or GCS bucket through a storage integration, with no credentials in SQL.
4. **COPY INTO vs. Snowpipe vs. Snowpipe Streaming?** Batch on a schedule; event-driven micro-batches from cloud storage; row-level streaming with second-level latency.
5. **How do you make loads auditable?** Use `METADATA$FILENAME` and `METADATA$FILE_ROW_NUMBER` audit columns and `COPY_HISTORY` / `LOAD_HISTORY`.
6. **Optimal file size for COPY?** Roughly 100–250 MB compressed per file, so the load runs in parallel across warehouse threads.

## 6. Explain it in an interview

> *"I built an idempotent bulk-load process: a reusable file format that rejects column-count mismatches, COPY with a transformation that stamps every row with its source file, and a validation-first approach. I dry-run with VALIDATION_MODE, load good rows with ON_ERROR = CONTINUE, then pull the rejects with VALIDATE() for quarantine. I reconciled row counts and amounts per file against independently computed totals."*

## 7. My results *(fill in after running)*

- Date run:
- Did every expected number match?
- Screenshot of the COPY result and the PARTIALLY_LOADED output:
