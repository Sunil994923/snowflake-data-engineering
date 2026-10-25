# POC 05: Time Travel, UNDROP and zero-copy cloning

> **Business scenario:** At 10:02, someone runs `UPDATE orders SET status = 'CANCELLED'` with no `WHERE` clause, and every order is now cancelled. Separately, developers need a full copy of production to test a change, without paying to duplicate terabytes or waiting hours.

**You will learn:** Time Travel (`AT` / `BEFORE` with `STATEMENT`, `OFFSET`, `TIMESTAMP`) · data retention · `UNDROP` · `SWAP WITH` · zero-copy cloning of tables and databases · Fail-safe · what clones don't include

**Time:** about 30 minutes · **Prerequisites:** POC 01 and POC 02

---

## 1. Concepts in plain words

Snowflake never edits data in place. Every change writes **new immutable micro-partitions** and keeps the old ones for a while. That one design gives you three features:

```mermaid
flowchart LR
    C[Current data<br/>what queries see] -->|change or DROP| TT[Time Travel<br/>1–90 days<br/>AT / BEFORE · UNDROP · clone]
    TT -->|retention ends| FS[Fail-safe<br/>7 days<br/>Snowflake Support only]
    FS --> P[Purged]
```

| Feature | What it does |
|---|---|
| **Time Travel** | Query or clone data as it was at a past point: `AT(OFFSET => -300)`, `AT(TIMESTAMP => …)`, `BEFORE(STATEMENT => '<query id>')` |
| **Retention** | `DATA_RETENTION_TIME_IN_DAYS`: 1 day by default. Up to 90 on Enterprise edition, 0 or 1 on Standard. Longer retention means more storage cost. |
| **UNDROP** | Restores a dropped table, schema or database within retention |
| **Zero-copy clone** | Creates a new object that *points to* the same micro-partitions. Instant, with no extra storage until either side changes. |
| **Fail-safe** | 7 more days after Time Travel, for disaster recovery by Snowflake only. Transient and temporary tables have none. |

`BEFORE(STATEMENT => query_id)` is the most precise way to recover: "the table exactly as it was before that statement ran."

## 2. Step-by-step

### Step 1: Recover from the bad UPDATE

Run [`sql/01_time_travel_recovery.sql`](sql/01_time_travel_recovery.sql) statement by statement.

1. A clone `ORDERS_TT_LAB` is your safe playground.
2. `SET bad_query_id = LAST_QUERY_ID();` captures the ID of the damaging statement. In real incidents you'd find it in **Monitoring → Query History**.
3. `BEFORE (STATEMENT => $bad_query_id)` shows the original statuses.
4. **Restore pattern:** clone the past version, then `ALTER TABLE … SWAP WITH …`. The swap is atomic, so users never see a half-restored table.

### Step 2: UNDROP

Run [`sql/02_undrop.sql`](sql/02_undrop.sql). `SHOW TABLES HISTORY` shows dropped tables with a `dropped_on` timestamp.

### Step 3: A dev environment in seconds

Run [`sql/03_zero_copy_clone_dev_env.sql`](sql/03_zero_copy_clone_dev_env.sql) as `SNOWMART_ADMIN`. The whole `SNOWMART` database becomes `SNOWMART_DEV` in seconds. Then you change DEV and prove PROD is untouched.

## 3. Expected output

**Step 1: status counts**

| Moment | Result |
|---|---|
| Baseline | COMPLETED 1485 · SHIPPED 331 · RETURNED 118 · CANCELLED 101 |
| After the bad UPDATE | CANCELLED 2035 |
| `BEFORE(STATEMENT => …)` | Same as the baseline |
| After clone + SWAP | Same as the baseline ✅ |

**Step 3: PROD vs. DEV after the changes in DEV**

| ENV | ORDERS | TEST_ROWS |
|---|---|---|
| PROD | 2035 | 0 |
| DEV | 1934 | 93 |

DEV: 2035 − 101 cancelled = 1934 orders. 99 orders have `order_id < 100100`, but 6 of them were cancelled and deleted first, which leaves 93.

## 4. Common errors

| Error | Cause / fix |
|---|---|
| `Time travel data is not available for table …` | The point in time is before the table existed, or outside retention. |
| `Object … already exists` on UNDROP | A new table with the same name exists. Rename it first. |
| The clone's view still shows PROD data | The view's SQL uses fully qualified names. That's a classic cloning gotcha. |
| `Insufficient privileges` on the database clone | Use `SNOWMART_ADMIN`, which has `CREATE DATABASE` from POC 01. |

## 5. Interview questions

1. **Time Travel vs. Fail-safe?** Time Travel is self-service (1–90 days). Fail-safe is 7 days, recoverable only through Snowflake Support, and meant for disasters.
2. **How do you recover from a bad UPDATE?** Find the query ID, run `CREATE TABLE x_restored CLONE x BEFORE(STATEMENT => id)`, validate it, then `ALTER TABLE x SWAP WITH x_restored`.
3. **How does zero-copy cloning work, and what does it cost?** It copies metadata only and shares micro-partitions. Storage costs grow only as either copy diverges.
4. **What isn't cloned?** Files in internal named stages, pipes on internal stages, and grants on the cloned container itself. Tasks come over suspended, and views keep their hard-coded names.
5. **Transient tables?** No Fail-safe and at most 1 day of Time Travel. Cheaper, which makes them good for staging or intermediate data you can rebuild.
6. **How do retention settings affect cost?** Longer retention keeps more changed micro-partitions. On frequently updated tables that can add a lot of storage.

## 6. Explain it in an interview

> *"I simulated an UPDATE without a WHERE clause and recovered precisely using Time Travel with BEFORE(STATEMENT => query_id), restoring through a clone plus an atomic SWAP so users never saw a partial state. I also built a full dev environment with a zero-copy database clone, proved production isolation with row counts, and documented the gotchas, like views with fully qualified names still reading production."*

## 7. My results *(fill in after running)*

- Date run:
- Query ID of my "bad" statement:
- Screenshot of PROD vs. DEV counts:
