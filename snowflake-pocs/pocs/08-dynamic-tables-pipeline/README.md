# POC 08: Declarative pipelines with dynamic tables

> **Business scenario:** SnowMart's BI team wants category revenue, customer lifetime value and daily sales that stay fresh (within an hour) as new orders land. In POC 04 you built incremental logic by hand with streams, tasks and MERGE. Here you get the same freshness by **declaring the result** and letting Snowflake work out how to keep it up to date.

**You will learn:** dynamic tables · `TARGET_LAG` (time-based and `DOWNSTREAM`) · incremental vs. full refresh · the pipeline DAG · manual refresh · `DYNAMIC_TABLE_REFRESH_HISTORY` · suspending pipelines · choosing between dynamic tables and streams + tasks

**Time:** about 30 minutes · **Prerequisites:** POC 01 and POC 02

---

## 1. Concepts in plain words

A **dynamic table** is a table defined by a query. You declare *what* the result should be and *how stale* it may get (`TARGET_LAG`). Snowflake schedules refreshes and, where possible, processes **only the changed rows** (incremental refresh).

```mermaid
flowchart LR
    O[(RAW.ORDERS_LIVE)] --> E
    C[(RAW.CUSTOMERS)] --> E
    P[(RAW.PRODUCTS)] --> E
    E[STAGING.DT_ORDERS_ENRICHED<br/>lag: DOWNSTREAM] --> R[ANALYTICS.DT_CATEGORY_REVENUE<br/>lag: 1 hour]
    E --> L[ANALYTICS.DT_CUSTOMER_LTV<br/>lag: 1 hour]
    E --> D[ANALYTICS.DT_DAILY_REVENUE<br/>lag: 1 hour]
```

| Setting | Meaning |
|---|---|
| `TARGET_LAG = '1 hour'` | Data is never more than about an hour behind the sources. The minimum is 60 seconds. |
| `TARGET_LAG = DOWNSTREAM` | Refresh only when a consumer needs it. Good for intermediate layers. |
| `REFRESH_MODE` (default `AUTO`) | Incremental when the query supports it, otherwise full |
| `WAREHOUSE` | Compute used for refreshes |

**Dynamic tables vs. streams + tasks (POC 04)**

| | Dynamic tables | Streams + tasks |
|---|---|---|
| You write | The final `SELECT` | Change detection, MERGE logic, scheduling |
| Incremental logic | Automatic (when supported) | Manual |
| Best for | Joins and aggregations that keep a result current | Procedural or custom logic: SCD2 history, external calls, multi-step side effects |
| Scheduling | By freshness target | By cron or interval |

Interview one-liner: *"Use dynamic tables when the result can be expressed as a query; use streams and tasks when you need procedural control, like SCD Type 2 history."*

## 2. Step-by-step

### Step 1: Build the pipeline

Run [`sql/01_dynamic_table_pipeline.sql`](sql/01_dynamic_table_pipeline.sql). Creating each dynamic table runs its first refresh, so they're populated immediately.

`SHOW DYNAMIC TABLES` lists 4 tables. Look at the `refresh_mode` column (and `refresh_mode_reason` if it's `FULL`) and at `target_lag`.

### Step 2: Query, add data, refresh

Run [`sql/02_query_and_new_data.sql`](sql/02_query_and_new_data.sql) statement by statement.

1. Note the "before" results.
2. Three new orders are inserted: two completed orders for customer 137 and one **cancelled** order for customer 52.
3. Manual `REFRESH`, upstream first. Without it, refresh would happen on its own within the hour.
4. Compare the "after" results. The cancelled order must have no effect.
5. `DYNAMIC_TABLE_REFRESH_HISTORY` shows `refresh_trigger` (`CREATION` / `MANUAL` / `SCHEDULED`) and `refresh_action` (`INCREMENTAL`, `FULL` or `NO_DATA`).
6. **Suspend** the dynamic tables at the end.

## 3. Expected output

**Category revenue: before**

| CATEGORY | ORDERS | REVENUE |
|---|---|---|
| Electronics | 352 | 21573069 |
| Home | 382 | 3567151 |
| Sports | 359 | 3339843 |
| Books | 395 | 691836 |
| Grocery | 328 | 422240 |

**After:** Electronics becomes `354 | 21848149` (+2 orders, +275,080). Every other category is unchanged.

**Top 5 customers: before**

| CUSTOMER_ID | CUSTOMER_NAME | LOYALTY_TIER | ORDERS | LIFETIME_REVENUE |
|---|---|---|---|---|
| 126 | Pooja Patel | BRONZE | 11 | 721913 |
| 80 | Isha Nair | BRONZE | 15 | 503721 |
| 137 | Nikhil Das | SILVER | 7 | 490198 |
| 52 | Aarav Gupta | BRONZE | 12 | 438741 |
| 114 | Arjun Patel | SILVER | 15 | 434555 |

**Top 5 customers: after**

| CUSTOMER_ID | CUSTOMER_NAME | LOYALTY_TIER | ORDERS | LIFETIME_REVENUE |
|---|---|---|---|---|
| **137** | **Nikhil Das** | **SILVER** | **9** | **765278** |
| 126 | Pooja Patel | BRONZE | 11 | 721913 |
| 80 | Isha Nair | BRONZE | 15 | 503721 |
| 52 | Aarav Gupta | BRONZE | 12 | 438741 |
| 114 | Arjun Patel | SILVER | 15 | 434555 |

Customer 52's cancelled order doesn't change their revenue.

**Daily revenue for 2026-07-01:** `WEB | 1 | 220064` and `MOBILE | 1 | 55016`.

**Analyst check:** `SNOWMART_ANALYST` can read `DT_CUSTOMER_LTV`, which has 200 customers, thanks to the future grant on dynamic tables from POC 01.

## 4. Common errors

| Error / symptom | Cause / fix |
|---|---|
| `Change tracking is not enabled …` | The DT owner must own (or be able to alter) the base tables. Here `SNOWMART_ENGINEER` owns `RAW`. |
| `refresh_mode = FULL` | Some query constructs can't refresh incrementally. Read `refresh_mode_reason`. |
| `Target lag … must be greater than or equal to upstream` | A downstream lag can't be shorter than its upstream dynamic table's lag. |
| Credits used overnight | DTs refresh on schedule while active. Suspend them when you're finished. |

## 5. Interview questions

1. **What is a dynamic table?** A declaratively defined table that Snowflake keeps fresh within a target lag, refreshing incrementally where it can.
2. **What does TARGET_LAG = DOWNSTREAM mean?** The table refreshes only when a dependent dynamic table needs it, so intermediate layers don't refresh needlessly.
3. **Dynamic tables vs. materialized views?** Materialized views are single-table, with limited SQL (no joins), and always current. Dynamic tables support joins, aggregations and chaining, and freshness is controlled by lag.
4. **Dynamic tables vs. streams + tasks?** See the comparison table above.
5. **How do you monitor them?** `SHOW DYNAMIC TABLES`, `DYNAMIC_TABLE_REFRESH_HISTORY`, and the Snowsight dynamic table graph view.
6. **Governance gap here?** `DT_CUSTOMER_LTV` exposes customer names to analysts. Apply the `NAME_MASK` policy from POC 06. Try it as an exercise.

## 6. Explain it in an interview

> *"I replaced hand-written incremental logic with a declarative dynamic table DAG: an enriched order layer with DOWNSTREAM lag feeding three 1-hour-lag marts. I added new orders, including a cancelled one, refreshed, and verified that the exact revenue changes matched independently computed values. I can explain when to choose dynamic tables over streams and tasks, and noticed a PII exposure that I'd fix with a masking policy."*

## 7. My results *(fill in after running)*

- Date run:
- `refresh_mode` reported for each dynamic table:
- Screenshot of the dynamic table graph (Snowsight → Data → Databases → SNOWMART → dynamic table → *Graph*):
