# POC 03: Semi-structured data with JSON, VARIANT and FLATTEN

> **Business scenario:** SnowMart's website and app emit clickstream events as nested JSON. Fields change often, for example when marketing adds campaign tags. The analytics team needs the data queryable *today*, without a schema migration every time the payload changes.

**You will learn:** `VARIANT` · schema-on-read · path notation (`raw:user.device.type`) · casting · `ARRAY_SIZE` / `TYPEOF` · `LATERAL FLATTEN` (inner vs. `OUTER`) · joining JSON with relational tables · typed staging views

**Time:** about 40 minutes · **Prerequisites:** POC 01 and POC 02 (the stage, `JSON_FORMAT` and the uploaded `events/` file)

---

## 1. Concepts in plain words

The input is one JSON object per line:

```json
{"event_id": "evt-00001", "event_ts": "2026-06-12T22:57:07Z", "event_type": "add_to_cart",
 "user": {"customer_id": 39, "device": {"type": "tablet", "os": "macos"}},
 "page": "/product",
 "items": [{"product_id": 3, "qty": 1, "price": 343}, {"product_id": 8, "qty": 1, "price": 1096}]}
```

| Concept | Meaning |
|---|---|
| **VARIANT** | A column type that stores any JSON, Avro, Parquet or XML value (up to 128 MB). Snowflake stores it in an optimized columnar format internally, so querying paths is fast. |
| **Schema-on-read** | Load first, decide the structure when querying. New fields never break the load. |
| **Path notation** | `raw:event_type` for a top-level key, `raw:user.device.type` for nested keys, `raw:items[0]` for an array element. |
| **Casting `::`** | Paths return VARIANT. `::STRING`, `::NUMBER` or `::TIMESTAMP_TZ` turn them into real types (strings lose their quotes). |
| **FLATTEN** | A table function that turns an array into rows: one row per element, with `value`, `index`, `key` and `path`. |
| **LATERAL** | Lets FLATTEN reference the row from the table on its left (`e.raw:items`). |
| **OUTER => TRUE** | Keeps parent rows that have no array (like a LEFT JOIN). |

```mermaid
flowchart LR
    J[clickstream_2026_06.json] -->|COPY INTO| R[(RAW.CLICKSTREAM_EVENTS<br/>raw VARIANT)]
    R -->|path + cast| V1[STAGING.STG_EVENTS<br/>1 row per event]
    R -->|LATERAL FLATTEN items| V2[STAGING.STG_EVENT_ITEMS<br/>1 row per item]
```

## 2. Step-by-step

### Step 1: Load the JSON

Run [`sql/01_load_json.sql`](sql/01_load_json.sql). **Expected:** `COUNT(*) = 500`. Click a `RAW` cell in Snowsight to see the formatted JSON.

### Step 2: Query with paths and casts

Run [`sql/02_query_variant.sql`](sql/02_query_variant.sql).

- Compare `as_variant` (`"page_view"`, with quotes) with `as_string` (`page_view`). Always cast in production queries.
- `item_count` is `NULL` for page views, because the key doesn't exist in those documents.
- **Schema evolution demo:** you insert an event with a brand-new `campaign` object. The load and every old query keep working; the new field is simply `NULL` for old events. The script deletes the test row afterwards.

### Step 3: Flatten arrays

Run [`sql/03_flatten_arrays.sql`](sql/03_flatten_arrays.sql).

- **Inner flatten:** 396 rows, because only events with items produce rows.
- **`OUTER => TRUE`:** 691 rows, which is 396 item rows plus 295 page views kept with `NULL` items.

### Step 4: Publish typed staging views

Run [`sql/04_staging_models.sql`](sql/04_staging_models.sql). Analysts now query `STAGING.STG_EVENTS` like any table; JSON paths stay hidden in one place.

## 3. Expected output

**Events by type**

| EVENT_TYPE | EVENTS |
|---|---|
| page_view | 295 |
| add_to_cart | 154 |
| purchase | 51 |

**Events by device**

| DEVICE_TYPE | EVENTS |
|---|---|
| tablet | 174 |
| mobile | 165 |
| desktop | 161 |

**Flattened items per event type**

| EVENT_TYPE | ITEM_ROWS | UNITS | AMOUNT |
|---|---|---|---|
| add_to_cart | 296 | 587 | 3521309 |
| purchase | 100 | 197 | 1335691 |

**Cart adds by product category** (JSON joined with `RAW.PRODUCTS`)

| CATEGORY | CART_ADDS | UNITS |
|---|---|---|
| Home | 72 | 142 |
| Grocery | 66 | 134 |
| Books | 60 | 112 |
| Electronics | 52 | 110 |
| Sports | 46 | 89 |

**Funnel**

| EVENT_TYPE | CUSTOMERS | EVENTS |
|---|---|---|
| page_view | 155 | 295 |
| add_to_cart | 106 | 154 |
| purchase | 44 | 51 |

## 4. Common errors

| Symptom | Cause / fix |
|---|---|
| Values show with `"quotes"` | Missing cast. Add `::STRING`. |
| `Numeric value '…' is not recognized` | The path holds text in some documents. Use `TRY_CAST(raw:x::STRING AS NUMBER)`. |
| Page views disappear after FLATTEN | Expected for an inner flatten. Use `OUTER => TRUE` to keep them. |
| Whole file loaded as 1 row | The JSON is one big array. Set `STRIP_OUTER_ARRAY = TRUE` in the file format. |
| Path returns NULL unexpectedly | Keys are **case-sensitive**: `raw:Event_Type` ≠ `raw:event_type`. |

## 5. Interview questions

1. **How does Snowflake store VARIANT data efficiently?** On load it extracts frequently used paths into columnar sub-columns with statistics, so `raw:event_type` queries can prune and scan like regular columns.
2. **Schema-on-read vs. schema-on-write?** Load raw JSON for resilience to change, then enforce types in staging views or tables. You get both flexibility and a typed contract for consumers.
3. **What does LATERAL FLATTEN do? What's OUTER for?** It explodes an array into rows correlated with the parent row; `OUTER => TRUE` keeps parents with empty or missing arrays.
4. **Path keys are case-sensitive; SQL identifiers aren't.** A common source of silent NULLs.
5. **When would you not keep data in VARIANT?** For heavily queried, stable fields: materialize them as typed columns for clarity, constraints and simpler SQL.

## 6. Explain it in an interview

> *"I ingested nested clickstream JSON into a VARIANT column for schema-on-read resilience, showed that a new campaign field arriving didn't break loads or existing queries, flattened item arrays with LATERAL FLATTEN (and explained OUTER), joined events to the product dimension, and exposed typed staging views so analysts never write JSON paths."*

## 7. My results *(fill in after running)*

- Date run:
- Did all numbers match?
- One query I wrote myself beyond the scripts:
