# Migration record: snowflake-data-engineering

Created on 2026-12-07 by consolidating 25 GitHub repositories into 7. The original repositories and local folders were **not modified**; they stay until the owner has reviewed this repository.

## Where everything came from

| Old repository | New folder |
|---|---|
| `github.com/Sunil994923/snowflake-pocs` | [`snowflake-pocs/`](snowflake-pocs/) |
| `github.com/Sunil994923/mysql-snowflake-pipeline` | [`mysql-snowflake-pipeline/`](mysql-snowflake-pipeline/) |

## How it was migrated

1. Full mirror backup of every source (`git clone --mirror`) in `C:\Sunil\my_github-consolidation\backup\mirrors\`.
2. Each source's default branch was rewritten with `git filter-repo --to-subdirectory-filter <folder>` (tags prefixed with the source name) and merged with `--allow-unrelated-histories`. Every commit keeps its original author, date and message.
3. Nothing inside an imported folder was edited. New files were added only at the root (README, this file, CI workflows, history exports).

## Verification

Each source file is compared by git blob id (identical id = byte-identical content) and file mode; each source commit by author, date and subject.

| Source | Subfolder | Files at source | Identical in target | Missing / changed | Commits at source | Found in target |
|---|---|---|---|---|---|---|
| snowflake-pocs | `snowflake-pocs/` | 60 | 60 | 0 | 2 | 2 |
| mysql-snowflake-pipeline | `mysql-snowflake-pipeline/` | 40 | 40 | 0 | 3 | 3 |

**Result: PASS**

## Notes

- CI: one root workflow per folder (path filter + working directory). Originals untouched inside each folder.

## After your review

- [ ] README badges in `mysql-snowflake-pipeline/` still point to the old repository's CI.
- [ ] Delete (or archive) the old repositories and local folders listed above.
