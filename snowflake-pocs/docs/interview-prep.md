# Snowflake interview prep

Use this after finishing the POCs. Each answer points to the POC where you did it yourself. In an interview, *"I implemented this, and here's what I found"* beats a memorised definition every time.

## Architecture (always asked)

**Q: Describe Snowflake's architecture.**
Three layers:
1. **Storage.** Compressed columnar micro-partitions in cloud object storage.
2. **Compute.** Independent virtual warehouses.
3. **Cloud services.** Metadata, optimizer, security, transactions and the result cache.

Because storage and compute are separate, workloads are isolated and each scales on its own. *(POC 01, POC 07)*

**Q: What is a micro-partition?**
An immutable file of about 50–500 MB uncompressed, with per-column min/max metadata that enables pruning. Snowflake creates them automatically on load. *(POC 07)*

**Q: How is Snowflake billed?**
Storage per TB per month; compute in credits per second while warehouses run (60-second minimum); cloud services only above 10% of daily compute; serverless features (tasks, clustering, Snowpipe) billed separately. *(POC 01, POC 07)*

## Loading

**Q: How would you load 1 TB of CSV files every day?**
Split into compressed files of about 100–250 MB, stage them externally (S3 plus a storage integration), and load with `COPY INTO` on a right-sized warehouse. Validate with `VALIDATION_MODE`, use `ON_ERROR` according to how critical the data is, and audit with `COPY_HISTORY`. For continuous arrival, use Snowpipe. *(POC 02)*

**Q: Why doesn't re-running COPY duplicate data?**
Load metadata (file name and checksum) is kept for 64 days per table. *(POC 02)*

**Q: How do you handle JSON whose schema keeps changing?**
Land it in a `VARIANT` column (schema-on-read), expose typed views, and use `FLATTEN` for arrays. New fields don't break anything. *(POC 03)*

## Pipelines

**Q: How do you implement CDC in Snowflake?**
Streams plus tasks. The stream tracks changes since its offset; a task with `WHEN SYSTEM$STREAM_HAS_DATA` runs a MERGE that consumes it. *(POC 04)*

**Q: Implement SCD Type 2.**
A stream plus a single MERGE using the double-row pattern (expire the old version, insert the new one), with `valid_from`/`valid_to`/`is_current`. Then validate that exactly one current row exists per key. *(POC 04)*

**Q: Dynamic tables or streams + tasks?**
Dynamic tables are declarative and incremental, good for joins and aggregations with a freshness target. Streams + tasks are procedural, for history, side effects or custom logic. *(POC 08)*

## Data protection

**Q: Someone ran an UPDATE without WHERE. What do you do?**
Find the query ID, `CLONE … BEFORE(STATEMENT => id)`, validate, then `SWAP WITH`. *(POC 05)*

**Q: How do you give developers production-like data quickly and cheaply?**
A zero-copy clone of the database. It's metadata only, so it's instant, and storage is shared until the data changes. Watch out: views with fully qualified names still point to production. *(POC 05)*

**Q: Time Travel vs. Fail-safe?**
Time Travel lasts 1–90 days and is self-service. Fail-safe lasts 7 days and only Snowflake Support can recover from it. *(POC 05)*

## Security and governance

**Q: Design an RBAC model.**
Functional roles (analyst → engineer → admin) granted up to SYSADMIN, privileges granted to roles not users, future grants, and least privilege proven with negative tests. *(POC 01)*

**Q: How do you hide PII from analysts but not from admins?**
Dynamic data masking policies using `IS_ROLE_IN_SESSION`, with columns classified by tags. *(POC 06)*

**Q: How do you restrict rows by region?**
A row access policy that looks up a mapping table, with default deny. *(POC 06)*

**Q: Gotcha you found?**
Secondary roles. With `DEFAULT_SECONDARY_ROLES = ('ALL')`, every granted role is active, so security tests must use `USE SECONDARY ROLES NONE`. *(POC 01, POC 06)*

## Performance

**Q: A query is slow. Walk me through it.**
Open the Query Profile and find the most expensive operator. Check partitions scanned vs. total (pruning), spilling (memory), join output explosion, and queuing (concurrency). Then fix it: better filters, clustering, a bigger warehouse or a multi-cluster warehouse. *(POC 07)*

**Q: What caches does Snowflake have?**
Metadata, the result cache (24 hours, free) and the warehouse local disk cache (lost on suspend). *(POC 07)*

## Your 60-second project pitch

> *"I built a Snowflake lab for a fictional retailer covering the full platform lifecycle: workload-isolated warehouses with resource monitors and a tested RBAC model; idempotent bulk loading with validation and error quarantine; JSON clickstream processing with FLATTEN; a CDC pipeline with streams and tasks producing an SCD Type 2 dimension; Time Travel recovery and zero-copy dev environments; PII masking and row-level security; performance tuning with pruning and caching analysis on 60 million rows; and a declarative dynamic table pipeline. Every result is reconciled against independently computed expected values."*
