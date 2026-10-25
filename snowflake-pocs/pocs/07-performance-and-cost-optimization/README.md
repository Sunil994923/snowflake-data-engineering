# POC 07: Performance tuning and cost optimization

> **Business scenario:** SnowMart's dashboards are getting slower and the monthly bill is rising. The team needs to explain *why* a query is slow, prove that a fix works with numbers, and find where credits are going.

**You will learn:** micro-partitions · partition pruning · clustering depth (`SYSTEM$CLUSTERING_INFORMATION`) · result cache vs. warehouse cache vs. metadata · the Query Profile · `GET_QUERY_OPERATOR_STATS` · spilling · `ACCOUNT_USAGE` cost analysis · when (not) to use clustering keys

**Time:** about 45 minutes · **Cost:** about 0.2–0.4 credits (it scans 60M rows) · **Prerequisites:** POC 01

---

## 1. Concepts in plain words

**Micro-partitions.** Snowflake stores every table as immutable, compressed columnar files of roughly 50–500 MB uncompressed. For each partition it keeps **min/max values per column** in metadata. If a query filters `WHERE l_shipdate BETWEEN '1995-01-01' AND '1995-01-31'`, Snowflake skips every partition whose date range can't match. That's **pruning**, and it's the #1 performance lever in Snowflake.

Pruning only works if similar values sit together. That's **clustering**:

```mermaid
flowchart LR
    subgraph Shuffled["Shuffled: every partition spans 1992–1998"]
      A1[P1: 1992..1998] --- A2[P2: 1992..1998] --- A3[P3: 1992..1998]
    end
    subgraph Sorted["Sorted by date: each partition spans a few days"]
      B1[P1: 1992-01..1992-02] --- B2[P2: 1995-01..1995-02] --- B3[P3: 1998-11..1998-12]
    end
    Q[WHERE ship date in Jan 1995] -.scans all.-> Shuffled
    Q -.scans P2 only.-> Sorted
```

**The three caches**

| Layer | Holds | Lifetime | Cost to read |
|---|---|---|---|
| **Metadata** | Row counts, min/max per partition | Always | Free: `COUNT(*)` returns instantly |
| **Result cache** | Full results of previous queries | 24 h (reset on reuse), invalidated if data changes | Free, no warehouse needed |
| **Warehouse (local disk) cache** | Raw data recently read by *that* warehouse | Until the warehouse suspends | Warehouse credits, but faster than remote storage |

That's why auto-suspend is a trade-off: suspending saves credits but loses the warehouse cache.

## 2. Step-by-step

### Step 1: Setup

Run [`sql/01_setup.sql`](sql/01_setup.sql). It returns `ORDERS = 15,000,000` and `LINEITEM = 59,986,052`. Notice that counting 60 million rows takes well under a second. That's the metadata cache.

### Step 2: Observe the caches

Run [`sql/02_caching_layers.sql`](sql/02_caching_layers.sql) statement by statement. After each query, click **Query Profile** (the "…" menu in the results pane).

| Run | What to look for |
|---|---|
| A (cold) | Longest duration; `pct_from_cache` ≈ 0 |
| B (warm) | Faster; `pct_from_cache` high (often 90–100%) |
| C / D (result cache on) | Duration in milliseconds; the profile shows **QUERY RESULT REUSE** and `bytes_scanned = 0` (C may already reuse B's result) |

Write your own timings in the results section at the bottom. They depend on your region and load, so there's no fixed "expected" value.

### Step 3: Pruning and clustering

Run [`sql/03_pruning_and_clustering.sql`](sql/03_pruning_and_clustering.sql). It creates two copies of the same 60M rows (shuffled vs. sorted by date) and runs an identical January 1995 query against both.

- **`SYSTEM$CLUSTERING_INFORMATION`:** `average_depth` is close to the total partition count for the shuffled table, and close to 1 for the sorted one.
- **Both queries:** identical results (same `LINE_ITEMS` and `GROSS`), because the data is the same.
- **Operator stats:** the shuffled table scans almost all partitions; the sorted one scans only a small fraction. Expect a reduction of more than 90%.

The tables are created as `TRANSIENT` (no Fail-safe storage cost) and dropped at the end.

### Step 4: Cost monitoring

Run [`sql/04_cost_monitoring.sql`](sql/04_cost_monitoring.sql), ideally the next day, because `ACCOUNT_USAGE` lags by up to a few hours. You'll see your credits per warehouse and your slowest queries, with pruning and spilling stats.

## 3. Tuning checklist (for interviews and real life)

| Symptom in Query Profile | Likely cause | Fix |
|---|---|---|
| Partitions scanned ≈ total | Filter can't prune | Filter on well-clustered columns; avoid wrapping filter columns in functions; consider a clustering key on very large tables |
| "Bytes spilled to remote storage" | Not enough memory | A bigger warehouse, or reduce data earlier (filter or aggregate first) |
| Huge "Join" output rows | Exploding join (duplicates) | Fix join keys or deduplicate first |
| Many queries queued | Concurrency | Multi-cluster warehouse (scale **out**) |
| Single big query is slow | Not enough compute | Bigger warehouse (scale **up**). Often the same cost, finished faster. |

**Cost levers:** auto-suspend 60 s · right-size per workload · resource monitors · result cache for dashboards · transient tables for rebuildable data · avoid `SELECT *` on wide tables (columnar storage means you only pay for the columns you read).

## 4. Interview questions

1. **What is micro-partition pruning?** Skipping partitions using per-partition min/max metadata. It's why clustering by common filter columns matters.
2. **When would you add a clustering key?** Multi-TB tables with selective filters on a stable column, where the natural load order doesn't cluster well. Not on small tables: automatic clustering costs credits.
3. **Explain the result cache.** Identical query text, unchanged data, same role privileges: the result is returned free for 24 hours, without a warehouse.
4. **Query is slow: what do you check first?** The Query Profile. Find the most expensive operator, then check pruning, spilling, join explosion and queuing.
5. **Scale up vs. scale out?** Up for heavy individual queries; out (multi-cluster) for many concurrent queries.
6. **How do you find what's costing money?** `WAREHOUSE_METERING_HISTORY`, `QUERY_HISTORY` sorted by elapsed time or bytes scanned, and resource monitors.

## 5. Explain it in an interview

> *"Using the 60-million-row TPC-H dataset, I demonstrated Snowflake's three caching layers with measured timings, then showed pruning: the same January query against shuffled vs. date-sorted copies dropped partitions scanned by over 90%, which I verified with SYSTEM$CLUSTERING_INFORMATION and GET_QUERY_OPERATOR_STATS. I built cost queries on ACCOUNT_USAGE to find the most expensive warehouses and queries, and the spilling and full-scan patterns that signal tuning opportunities."*

## 6. My results *(fill in after running; these are YOUR measurements)*

| Measurement | Value |
|---|---|
| Run A (cold) duration | |
| Run B (warm) duration / % from cache | |
| Run D (result cache) duration | |
| Shuffled: partitions scanned / total | |
| Sorted: partitions scanned / total | |
| Shuffled `average_depth` / sorted `average_depth` | |
