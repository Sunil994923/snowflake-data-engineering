# POC 01: Foundations, warehouses, RBAC and cost guardrails

> **Business scenario:** SnowMart is moving its analytics to Snowflake. Before any data arrives, the platform team needs compute that is sized per workload and can't run up a surprise bill, plus an access model where engineers can build and analysts can only read curated data.

**You will learn:** virtual warehouses · auto-suspend/resume · resource monitors · role-based access control (RBAC) · role hierarchy · future grants · layered schemas · testing access with negative tests

**Time:** about 30 minutes · **Cost:** well under 1 credit · **Required by:** every later POC

---

## 1. Concepts in plain words

**Storage and compute are separate.** Data lives in Snowflake's storage layer. *Virtual warehouses* are clusters of compute that you start, resize and stop independently. Three teams can query the same table on three different warehouses without slowing each other down. You pay for storage per TB per month and for warehouses per second while they run (60-second minimum).

| Warehouse setting | What it does | Why it matters |
|---|---|---|
| `WAREHOUSE_SIZE` | XS, S, M, L…; each size up doubles compute and credits per hour | Bigger warehouses speed up large queries, not small ones |
| `AUTO_SUSPEND = 60` | Stops the warehouse after 60 seconds idle | Idle warehouses are the #1 source of wasted credits |
| `AUTO_RESUME = TRUE` | Starts it automatically when a query arrives | Users never have to start it by hand |
| `INITIALLY_SUSPENDED` | Created stopped | No charge just for creating it |

**Resource monitor.** A credit budget attached to warehouses. It can *notify* or *suspend* when usage crosses a threshold. This is your protection against a runaway query or a task that loops.

**RBAC.** In Snowflake, privileges are granted to **roles**, and roles are granted to **users**. Never to users directly.

```mermaid
flowchart BT
    AN[SNOWMART_ANALYST<br/>read ANALYTICS] --> EN[SNOWMART_ENGINEER<br/>load + transform]
    EN --> AD[SNOWMART_ADMIN<br/>owns database, policies]
    AD --> SYS[SYSADMIN]
    SYS --> ACC[ACCOUNTADMIN]
    SEC[SECURITYADMIN<br/>manages roles and grants] --> ACC
```

A parent role inherits all privileges of its children. Granting `SNOWMART_ADMIN` to `SYSADMIN` follows Snowflake's recommendation: system admins can always manage objects your custom roles create.

**System roles you will use**

| Role | Use it for |
|---|---|
| `ACCOUNTADMIN` | Account-level settings only (resource monitors, account privileges). Avoid for daily work. |
| `SECURITYADMIN` | Creating roles and managing grants |
| `SYSADMIN` | Creating warehouses and databases |

**Future grants** (`GRANT SELECT ON FUTURE TABLES IN SCHEMA …`) automatically apply to tables created *later*. Without them, every new table would need a manual grant, and analysts would hit "not authorized" errors.

**Layered schemas:** `RAW` (as received) → `STAGING` (cleaned) → `ANALYTICS` (business-ready) → plus `GOVERNANCE` for security policies.

## 2. What you will build

```mermaid
flowchart LR
    subgraph Compute
      L[SNOWMART_LOAD_WH]:::wh
      T[SNOWMART_TRANSFORM_WH]:::wh
      A[SNOWMART_ANALYTICS_WH]:::wh
    end
    RM[[SNOWMART_MONITOR<br/>10 credits / month]] -.-> L & T & A
    subgraph SNOWMART database
      RAW --> STAGING --> ANALYTICS
      GOVERNANCE
    end
    classDef wh fill:#e0f2fe,stroke:#0284c7
```

## 3. Prerequisites

- A Snowflake account. A free 30-day trial works; see [docs/00-getting-started.md](../../docs/00-getting-started.md).
- A login with `ACCOUNTADMIN` (trial users have it).

## 4. Step-by-step

Open **Snowsight → Projects → Worksheets → + (SQL worksheet)**. Paste each script, then run it **statement by statement** (Ctrl/Cmd + Enter runs the statement under the cursor). Read the result of each statement before you move on.

### Step 1: Create warehouses and a resource monitor

Run [`sql/01_warehouses_and_monitor.sql`](sql/01_warehouses_and_monitor.sql).

- `SHOW WAREHOUSES LIKE 'SNOWMART%'` lists 3 warehouses with `state = SUSPENDED`, `size = X-Small`, `auto_suspend = 60` and `resource_monitor = SNOWMART_MONITOR`.
- `SHOW RESOURCE MONITORS` shows `credit_quota = 10` and `frequency = MONTHLY`.

> 💡 **Try it:** run `ALTER WAREHOUSE SNOWMART_ANALYTICS_WH SET WAREHOUSE_SIZE = 'SMALL';`, then `SHOW WAREHOUSES`. Resizing is instant. Set it back to `XSMALL`.

### Step 2: Create roles and the hierarchy

Run [`sql/02_roles_and_hierarchy.sql`](sql/02_roles_and_hierarchy.sql).

- `SET my_user = CURRENT_USER()` plus `IDENTIFIER($my_user)` grants the roles to *you* without hard-coding your username.
- Account-level privileges for later POCs (tasks, masking, cloning) are granted once here. That way you can see in one place everything the lab is allowed to do.

**Check:** `SHOW GRANTS OF ROLE SNOWMART_ANALYST` lists the role `SNOWMART_ENGINEER` and your user.

### Step 3: Create the database, schemas and grants

Run [`sql/03_database_schemas_grants.sql`](sql/03_database_schemas_grants.sql) as `SNOWMART_ADMIN`.

**Check:**
- `SHOW SCHEMAS IN DATABASE SNOWMART` lists `RAW, STAGING, ANALYTICS, GOVERNANCE`, plus `INFORMATION_SCHEMA` and `PUBLIC`.
- `SHOW FUTURE GRANTS IN SCHEMA SNOWMART.ANALYTICS` shows `SELECT` on `TABLE`, `VIEW` and `DYNAMIC_TABLE` for `SNOWMART_ANALYST`.

### Step 4: Prove it, with negative tests

Run [`sql/04_verify_least_privilege.sql`](sql/04_verify_least_privilege.sql) **one statement at a time**.

| Statement | Expected result |
|---|---|
| 4a/4b: engineer creates tables | ✅ succeeds |
| 4c: analyst reads `ANALYTICS.RBAC_SMOKE_TEST` | ✅ 1 row |
| 4d: analyst reads `RAW.RBAC_SMOKE_TEST` | ❌ `Schema 'SNOWMART.RAW' does not exist or not authorized.` **This failure is the success.** |
| 4e: analyst uses `SNOWMART_LOAD_WH` | ❌ fails, because analysts have no usage on that warehouse |

> ⚠️ **Secondary roles gotcha.** Newer accounts activate *all* your roles at once by default ("secondary roles"). Then the analyst test in 4d would succeed, because your admin role is still active in the background. The script runs `USE SECONDARY ROLES NONE` first to test the primary role alone. This is a great interview talking point.

## 5. Validation checklist

- [ ] 3 warehouses, all X-Small, auto-suspend 60 s, attached to `SNOWMART_MONITOR`
- [ ] 3 custom roles in the hierarchy `ANALYST → ENGINEER → ADMIN → SYSADMIN`
- [ ] `SNOWMART` database with 4 custom schemas
- [ ] Analyst can read `ANALYTICS` and is denied `RAW`

## 6. Common errors

| Error | Cause | Fix |
|---|---|---|
| `Insufficient privileges to operate on account` | Running monitor or account grants without `ACCOUNTADMIN` | `USE ROLE ACCOUNTADMIN;` before those statements |
| `SQL access control error … CREATE DATABASE` | Step 2 not run yet, so `SNOWMART_ADMIN` lacks `CREATE DATABASE` | Run Step 2 first |
| Analyst *can* read `RAW` | Secondary roles are active | `USE SECONDARY ROLES NONE;` |
| `No active warehouse selected` | Session has no warehouse | `USE WAREHOUSE SNOWMART_TRANSFORM_WH;` |

## 7. Interview questions

1. **How does Snowflake separate storage and compute, and why does it matter?** Storage is centralized; warehouses are independent compute clusters reading the same data. This gives workload isolation, independent scaling and per-second billing for compute only while it runs.
2. **Scale up vs. scale out?** Scale *up* (a bigger size) for complex queries. Scale *out* (multi-cluster warehouses, Enterprise edition) for many concurrent users.
3. **How do you control Snowflake costs?** Auto-suspend, right-sized warehouses per workload, resource monitors, and monitoring `ACCOUNT_USAGE.WAREHOUSE_METERING_HISTORY` (POC 07).
4. **Why not give users privileges directly?** Roles are reusable and auditable. When someone changes team you swap their role, not dozens of grants.
5. **What are future grants?** Grants applied automatically to objects created later in a schema or database.
6. **Why shouldn't you use ACCOUNTADMIN for daily work?** Least privilege. Mistakes made with the most powerful role have the biggest blast radius. Use `SYSADMIN` and custom roles instead.

## 7b. Explain it in an interview (STAR)

> *"I designed the access model for a retail analytics lab: three workload-isolated X-Small warehouses with 60-second auto-suspend under a 10-credit monthly resource monitor, and a functional role hierarchy (analyst → engineer → admin → SYSADMIN). Future grants keep new analytics tables visible to analysts automatically. I verified the model with negative tests, which is how I found that secondary roles must be disabled to test least privilege correctly."*

## 8. Cleanup

Keep everything: later POCs depend on it. When you've finished the whole lab, run [`sql/99_cleanup.sql`](sql/99_cleanup.sql).

## 9. My results *(fill in after running)*

- Date run:
- Screenshot of `SHOW WAREHOUSES` (save to `screenshots/`):
- What surprised me:
