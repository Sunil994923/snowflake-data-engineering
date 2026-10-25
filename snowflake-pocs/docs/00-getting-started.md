# Getting started: set up your Snowflake lab

This guide takes you from zero to ready-to-run-POC-01 in about 15 minutes.

## 1. Create a free trial account

1. Go to <https://signup.snowflake.com/> and sign up. **No credit card is needed.** The trial gives you 30 days and free credits.
2. Choose:
   - **Edition: Enterprise.** POC 06 (masking and row access policies) needs Enterprise features.
   - **Cloud and region:** any. AWS in a region near you is fine.
3. Activate the account from the email and set your username and password.
4. **Bookmark your account URL**, e.g. `https://<org>-<account>.snowflakecomputing.com`.

> Your trial user has the `ACCOUNTADMIN` role, which the setup steps need.

## 2. A 2-minute tour of Snowsight (the web UI)

| Where | What you use it for |
|---|---|
| **Projects → Worksheets** | Writing and running SQL. **This is where you'll spend most of your time.** |
| **Data → Databases** | Browsing databases, schemas, tables, stages and dynamic table graphs |
| **Ingestion → Add Data** | Uploading local files to a stage (POC 02) |
| **Monitoring → Query History** | Every query, its duration and its **Query Profile** (POC 07) |
| **Admin → Cost Management** | Credit usage |
| Top-left role selector | Shows the current role and warehouse. Scripts switch these with `USE ROLE` / `USE WAREHOUSE`. |

## 3. How to run the scripts

1. **Projects → Worksheets → + → SQL Worksheet**.
2. Paste a script from a POC's `sql/` folder.
3. Put your cursor in a statement and press **Ctrl + Enter** (Cmd + Enter on Mac). This runs **one statement**.
4. Read the result before moving on. The POC READMEs tell you what you should see.

Avoid "Run All" while learning. Some statements are *meant* to fail (negative security tests), and seeing each result is the point.

## 4. Get the data files

Clone or download this repository. The data lives in `data/`:

```
data/
├── customers.csv            200 customers (with PII: email, phone)
├── products.csv             30 products in 5 categories
├── orders/                  6 monthly files, 2,035 orders (Jan–Jun 2026)
├── bad/orders_with_errors.csv   5 rows, 3 deliberately broken (POC 02)
└── events/clickstream_2026_06.json   500 nested JSON events (POC 03)
```

The data is generated deterministically by `scripts/generate_data.py`, so the expected outputs in each README always match.

## 5. Keep costs at zero surprises

- All warehouses in this lab are **X-Small** with **60-second auto-suspend**.
- A **resource monitor** (POC 01) suspends them at 10 credits per month.
- Suspend tasks (POC 04) and dynamic tables (POC 08) when you finish, as each README reminds you.
- The whole lab uses well under 2 credits.

## 6. Check your own results (optional)

To double-check any expected number locally:

```bash
pip install duckdb
python scripts/expected_outputs.py
```

## 7. Recommended order

POC 01 is required first (it creates roles, warehouses and the database). POC 02 loads the data used by POCs 03–08. After that, the order is flexible, but the numbering follows a natural learning path.

➡️ Start with [POC 01: Foundations](../pocs/01-foundations-warehouses-rbac/).
