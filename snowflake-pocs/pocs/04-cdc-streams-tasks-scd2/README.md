# POC 04: Change data capture with Streams, Tasks and SCD Type 2

> **Business scenario:** Customers change their city and loyalty tier in the CRM. Finance asks: *"What tier was this customer in when they placed that order?"* Overwriting the old value destroys that answer. SnowMart needs an automated pipeline that captures every change and keeps the full history.

**You will learn:** table streams (CDC) · `METADATA$ACTION` / `METADATA$ISUPDATE` · stream offsets and consumption · tasks and schedules · `WHEN SYSTEM$STREAM_HAS_DATA` · task graphs (`AFTER`) · `EXECUTE TASK` · `TASK_HISTORY` · SCD Type 2 with a single `MERGE` · zero-copy clone (preview of POC 05)

**Time:** about 60 minutes · **Prerequisites:** POC 01 and POC 02 (`RAW.CUSTOMERS` loaded)

---

## 1. Concepts in plain words

**Stream.** A bookmark (an *offset*) on a table's change history. Querying the stream returns the rows that changed since the bookmark, with extra columns:

| Column | Values |
|---|---|
| `METADATA$ACTION` | `INSERT` or `DELETE` |
| `METADATA$ISUPDATE` | `TRUE` when the row is half of an UPDATE (an update = DELETE old + INSERT new) |
| `METADATA$ROW_ID` | Stable ID of the source row |

A stream stores **no data**. The bookmark moves forward only when the stream is read inside a **DML statement** (INSERT, MERGE…) that commits. A plain `SELECT` doesn't consume it, so you can inspect it safely.

**Task.** Scheduled SQL. With `WHEN SYSTEM$STREAM_HAS_DATA(...)`, a task checks the stream each minute and only starts a warehouse when there are changes. No changes means no cost. Tasks can form a **graph**: a child task declared `AFTER` its parent runs when the parent succeeds.

**SCD Type 2.** A Slowly Changing Dimension that keeps history: each change closes the current version (`valid_to`, `is_current = FALSE`) and inserts a new one.

| SCD type | Behaviour | Use when |
|---|---|---|
| Type 1 | Overwrite | History doesn't matter (typo fixes) |
| **Type 2** | **New row per change** | **History matters (tier, address, price)** |
| Type 3 | Previous value in an extra column | Only the last change matters |

```mermaid
flowchart LR
    U[UPDATE / INSERT / DELETE<br/>on RAW.CRM_CUSTOMERS] --> S[(CRM_CUSTOMERS_STREAM<br/>offset)]
    S -->|WHEN STREAM_HAS_DATA<br/>every 1 min| T1[TASK_APPLY_CUSTOMER_CDC<br/>MERGE SCD2]
    T1 --> D[(STAGING.DIM_CUSTOMER_SCD2)]
    T1 -->|AFTER| T2[TASK_LOG_SCD2_STATS]
    T2 --> L[(SCD2_RUN_LOG)]
```

**The single-MERGE SCD2 trick.** An update must do two things to the dimension: *expire* the old version and *insert* the new one. One `MERGE` can only take one action per source row, so each changed row is fed in twice:

| Copy | `merge_key` | Matches the current row? | Action |
|---|---|---|---|
| 1 (UPDATE, DELETE) | `customer_id` | yes | `WHEN MATCHED`: expire |
| 2 (INSERT, UPDATE) | `NULL` | never | `WHEN NOT MATCHED`: insert the new version |

## 2. Step-by-step

### Step 1: Source, dimension and stream

Run [`sql/01_source_stream_and_dimension.sql`](sql/01_source_stream_and_dimension.sql).

- `RAW.CRM_CUSTOMERS` is a **zero-copy clone** of `RAW.CUSTOMERS`. It's created instantly with no extra storage, and it isolates this POC's changes so other POCs' expected numbers stay valid.
- The dimension gets its initial full load: 200 current rows.
- The stream is created **after** the initial load, so it captures only new changes. `has_data = FALSE`.

### Step 2: Create and start the task graph

Run [`sql/02_tasks.sql`](sql/02_tasks.sql). Read the `MERGE` comments carefully; this is the heart of the POC. `SHOW TASKS` lists both tasks with `state = started`.

### Step 3: Simulate changes

Run [`sql/03_simulate_changes.sql`](sql/03_simulate_changes.sql) **statement by statement**.

| Batch | Change | Customers |
|---|---|---|
| 1 | Tier upgrades | 1 (SILVER→GOLD), 2 and 3 (BRONZE→SILVER) |
| 1 | Moved city | 10 (Hyderabad/SOUTH → Mumbai/WEST) |
| 1 | New customer | 201 |
| 1 | Deleted | 200 |
| 2 | Second upgrade | 2 (SILVER→GOLD) |

- **Stream inspection:** 10 rows. That's 4 updates × 2 (`DELETE` + `INSERT`, both with `ISUPDATE = TRUE`), plus 1 `INSERT` and 1 `DELETE`.
- **`EXECUTE TASK`:** runs the graph immediately. After about a minute, `TASK_HISTORY` shows `SUCCEEDED` for both tasks.
- **After the run:** `SYSTEM$STREAM_HAS_DATA = FALSE`, because the MERGE consumed the stream.

> If the 1-minute schedule fires before your `EXECUTE TASK`, the manual run is `SKIPPED` (the stream is already empty). That's correct behaviour; the result is the same.

### Step 4: Verify the history

Run [`sql/04_verify_scd2.sql`](sql/04_verify_scd2.sql), and **suspend the task at the end**.

## 3. Expected output

**Shape after both batches** (verified by running the same MERGE logic locally on the same data)

| TOTAL_VERSIONS | CURRENT_ROWS | HISTORY_ROWS | DELETED_ROWS |
|---|---|---|---|
| 206 | 200 | 6 | 1 |

**History of changed customers** (timestamps will differ)

| CUSTOMER_ID | LOYALTY_TIER | CITY | REGION | IS_CURRENT | IS_DELETED |
|---|---|---|---|---|---|
| 1 | SILVER | Jaipur | NORTH | FALSE | FALSE |
| 1 | GOLD | Jaipur | NORTH | TRUE | FALSE |
| 2 | BRONZE | Pune | WEST | FALSE | FALSE |
| 2 | SILVER | Pune | WEST | FALSE | FALSE |
| 2 | GOLD | Pune | WEST | TRUE | FALSE |
| 3 | BRONZE | Chandigarh | NORTH | FALSE | FALSE |
| 3 | SILVER | Chandigarh | NORTH | TRUE | FALSE |
| 10 | BRONZE | Hyderabad | SOUTH | FALSE | FALSE |
| 10 | BRONZE | Mumbai | WEST | TRUE | FALSE |
| 200 | SILVER | Ahmedabad | WEST | FALSE | TRUE |
| 201 | BRONZE | Hyderabad | SOUTH | TRUE | FALSE |

**SCD2 data-quality rules:** all 3 return `0` violations. **`SCD2_RUN_LOG`:** 2 rows, one per successful graph run.

## 4. Common errors

| Symptom | Cause / fix |
|---|---|
| `Cannot execute task, EXECUTE TASK privilege must be granted to owner role` | Run POC 01 Step 2 (account-level `EXECUTE TASK`). |
| Task state `SKIPPED` | The `WHEN` condition was false: the stream was empty. Expected when nothing changed. |
| Stream empty right after your UPDATE | It was already consumed by a scheduled run. Check `TASK_HISTORY`. |
| `Stream … has become stale` | Not consumed within the table's data retention period. Recreate it and do a full reload. |
| Credits keep ticking | The root task is still `started`. Run `ALTER TASK … SUSPEND`. |

## 5. Interview questions

1. **How do streams work, and do they store data?** No. A stream holds an offset into the table's versioned change history; querying it computes the delta since the offset.
2. **When does a stream's offset advance?** When the stream is used in a DML statement whose transaction commits. Plain SELECTs don't advance it.
3. **How does an UPDATE appear in a stream?** As a DELETE plus INSERT pair, both with `METADATA$ISUPDATE = TRUE`.
4. **How do you avoid paying for tasks when there is no data?** `WHEN SYSTEM$STREAM_HAS_DATA(...)`: the condition is checked in the cloud services layer without starting a warehouse.
5. **Implement SCD Type 2 in Snowflake.** Use a stream plus a MERGE with the double-row pattern (expire and insert), with `valid_from`/`valid_to`/`is_current`, and check that each customer has exactly one current row.
6. **Serverless vs. warehouse tasks?** Serverless tasks (no `WAREHOUSE`) are sized and billed by Snowflake. They're good for short, frequent jobs. Warehouse tasks fit when you already have a running warehouse or need predictable sizing.
7. **Standard vs. append-only stream?** Append-only tracks only inserts. It's cheaper and ideal for insert-only event tables.

## 6. Explain it in an interview

> *"I built an automated CDC pipeline: a stream on the CRM customer table feeds a task that only runs when the stream has data, applying changes as SCD Type 2 with a single MERGE using the double-row pattern. A child task logs dimension statistics after each run. I tested updates, a city move, an insert, a delete and repeated changes to one customer, and validated SCD2 invariants such as exactly one current version per customer."*

## 7. My results *(fill in after running)*

- Date run:
- Screenshot of `TASK_HISTORY` and the customer history query:
- What I learned about stream consumption:
