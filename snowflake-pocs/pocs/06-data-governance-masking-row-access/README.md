# POC 06: Data governance with tags, dynamic masking and row access policies

> **Business scenario:** SnowMart's `CUSTOMER_360` table holds names, emails, phone numbers and revenue. Under data-protection rules, regional analysts may see **only their own region's customers**, and **never the raw contact details**. Admins need full access. And all of it should work without maintaining a separate copy or view per team.

**You will learn:** object tagging for PII classification · dynamic data masking policies · row access policies with a mapping table · `IS_ROLE_IN_SESSION` · `TAG_REFERENCES` / `POLICY_REFERENCES` · default-deny design · testing security as different roles

**Edition:** masking and row access policies need **Enterprise** edition or higher. Trial accounts are Enterprise by default.
**Time:** about 45 minutes · **Prerequisites:** POC 01 and POC 02

---

## 1. Concepts in plain words

| Control | Question it answers | Applied |
|---|---|---|
| **Tag** | *What* is this column? (e.g. `PII_TYPE = 'EMAIL'`) | Metadata; drives discovery and audits |
| **Masking policy** | *What value* may this role see in this column? | At query time, per column |
| **Row access policy** | *Which rows* may this role see? | At query time, per table |

Policies are **schema-level objects**, separate from tables. One policy can protect hundreds of columns, and changing the policy changes protection everywhere at once. Owners of the data don't even need to know the rules: that's **separation of duties**.

```mermaid
flowchart LR
    Q[SELECT * FROM CUSTOMER_360] --> RAP{Row access policy<br/>REGION_RAP}
    RAP -->|ADMIN| ALL[All 200 rows]
    RAP -->|ANALYST_NORTH| N[49 NORTH rows]
    RAP -->|ANALYST_SOUTH| S[41 SOUTH rows]
    RAP -->|no mapping| Z[0 rows: default deny]
    N & S --> M{Masking policies}
    M --> OUT["R**** · *****@example.com · XXXXXXXX5454"]
```

`IS_ROLE_IN_SESSION('X')` is true if role X is the current role, a secondary role, **or inherited** by them. It's the recommended check because it respects the role hierarchy, unlike `CURRENT_ROLE() = 'X'`.

## 2. Step-by-step

### Step 1: Build the table and regional roles

Run [`sql/01_build_customer_360.sql`](sql/01_build_customer_360.sql). `CUSTOMER_360` has 200 rows. Two roles are created: `ANALYST_NORTH` and `ANALYST_SOUTH`.

### Step 2: Tag and mask

Run [`sql/02_tags_and_masking.sql`](sql/02_tags_and_masking.sql).

- `TAG_REFERENCES_ALL_COLUMNS` returns 3 tagged columns: `FULL_NAME = NAME`, `EMAIL = EMAIL` and `PHONE = PHONE`.
- `POLICY_REFERENCES` returns 3 masking policies attached to the table.

### Step 3: Row-level security

Run [`sql/03_row_access_policy.sql`](sql/03_row_access_policy.sql). The policy looks up the `REGION_ACCESS` mapping table. Giving a new team access is an `INSERT`, not a code change.

### Step 4: Test as every role

Run [`sql/04_test_as_each_role.sql`](sql/04_test_as_each_role.sql) **one statement at a time**.

> ⚠️ It starts with `USE SECONDARY ROLES NONE`. Your user also holds `SNOWMART_ADMIN`. With secondary roles active, `IS_ROLE_IN_SESSION('SNOWMART_ADMIN')` is true for *every* role you switch to, so all tests would show full, unmasked data.

## 3. Expected output

**Aggregates per role** (revenue = COMPLETED + SHIPPED orders)

| Role | REGION | CUSTOMERS | ORDERS | REVENUE |
|---|---|---|---|---|
| SNOWMART_ADMIN | EAST | 61 | 569 | 9411944 |
| | NORTH | 49 | 458 | 7818876 |
| | SOUTH | 41 | 369 | 5909594 |
| | WEST | 49 | 420 | 6453725 |
| ANALYST_NORTH | NORTH | 49 | 458 | 7818876 |
| ANALYST_SOUTH | SOUTH | 41 | 369 | 5909594 |
| SNOWMART_ANALYST | *(no rows)* | 0 | | |

**Row-level output**

| Role | CUSTOMER_ID | FULL_NAME | EMAIL | PHONE | REGION |
|---|---|---|---|---|---|
| SNOWMART_ADMIN | 1 | Rahul Das | rahul.das1@example.com | +91-9649565454 | NORTH |
| SNOWMART_ADMIN | 2 | Varun Das | varun.das2@example.com | +91-9884410270 | WEST |
| ANALYST_NORTH | 1 | R**** | \*\*\*\*\*@example.com | XXXXXXXX5454 | NORTH |
| ANALYST_NORTH | 3 | N**** | \*\*\*\*\*@example.com | XXXXXXXX2461 | NORTH |
| ANALYST_NORTH | 16 | S**** | \*\*\*\*\*@example.com | XXXXXXXX3934 | NORTH |

**Filter on a masked column:** `ANALYST_NORTH` counting `email LIKE 'rahul%'` gets `0`. Predicates see the *masked* value, so masking can't be bypassed with clever WHERE clauses.

## 4. Common errors

| Error / symptom | Cause / fix |
|---|---|
| Analyst sees unmasked data | Secondary roles are active. Run `USE SECONDARY ROLES NONE`. |
| `Unsupported feature 'MASKING POLICY'` | Standard edition account. Masking needs Enterprise. |
| `Policy … is already attached` | Detach first: `ALTER TABLE … MODIFY COLUMN email UNSET MASKING POLICY;` |
| Can't drop a policy | It's still attached. `POLICY_REFERENCES` shows where. |
| Masking policy return type error | The policy must return the same data type as its input column. |

## 5. Interview questions

1. **Dynamic masking vs. secure views?** Masking is defined once per column type and applies everywhere the column is queried. Secure views need a separate view per audience and are easy to bypass if users can reach the base table.
2. **How do row access policies work with mapping tables?** The policy body runs per row, with the owner's rights, and looks up which roles may see which values. Access becomes data-driven.
3. **CURRENT_ROLE() vs. IS_ROLE_IN_SESSION()?** `CURRENT_ROLE` checks only the primary role. `IS_ROLE_IN_SESSION` respects the role hierarchy and secondary roles.
4. **Can a user bypass masking with WHERE or JOIN?** No. Masking is applied wherever the column is referenced, including predicates.
5. **What are tags for?** Classification, discovery (`TAG_REFERENCES`), cost attribution and **tag-based masking**, where a masking policy attached to a tag automatically protects every column with that tag.
6. **What's separation of duties here?** Governance admins own the policies in `GOVERNANCE`; data engineers own the tables but can't change who sees what.

## 6. Explain it in an interview

> *"I implemented column- and row-level security on a customer 360 table: tags classify the PII columns, masking policies show admins full values while analysts get partial masks, and a mapping-table-driven row access policy restricts each regional analyst to their region with default deny. I verified it by running the same queries under four roles, and I found that secondary roles must be disabled when testing, because IS_ROLE_IN_SESSION also counts them."*

## 7. My results *(fill in after running)*

- Date run:
- Screenshot comparing ADMIN and ANALYST_NORTH output:
- One more policy I designed myself (e.g. mask `revenue` for non-GOLD-tier analysts):
