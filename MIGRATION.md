# Migration record: snowflake-data-engineering

Created on 2026-12-07 by consolidating 25 GitHub repositories into 7. After review, the owner deleted the old GitHub repositories the same day; full mirror backups of all of them are in `C:\Sunil\my_github-consolidation\backup\mirrors\`. The old local folders in `C:\Sunil\my_github` were not modified.

## Where everything came from

| Old repository | New folder |
|---|---|
| `github.com/Sunil994923/snowflake-pocs` | [`snowflake-pocs/`](snowflake-pocs/) |
| `github.com/Sunil994923/mysql-snowflake-pipeline` | [`mysql-snowflake-pipeline/`](mysql-snowflake-pipeline/) |

## How it was migrated

1. Full mirror backup of every source (`git clone --mirror`) in `C:\Sunil\my_github-consolidation\backup\mirrors\`.
2. Each source's default branch was rewritten with `git filter-repo --to-subdirectory-filter <folder>` (tags prefixed with the source name) and merged with `--allow-unrelated-histories`. Every commit keeps its original author, date and message.
3. Nothing inside an imported folder was edited during the import. New files were added only at the root (README, this file, CI workflows, history exports). One later commit changed links only (see *Changes after import*).

## Verification

Each source file is compared by git blob id (identical id = byte-identical content) and file mode; each source commit by author, date and subject. Files are compared as they were right after the import (commit `f07febb^`), before the link fix.

| Source | Subfolder | Files at source | Identical in target | Missing / changed | Commits at source | Found in target |
|---|---|---|---|---|---|---|
| snowflake-pocs | `snowflake-pocs/` at `f07febb^` | 60 | 60 | 0 | 2 | 2 |
| mysql-snowflake-pipeline | `mysql-snowflake-pipeline/` at `f07febb^` | 40 | 40 | 0 | 3 | 3 |

**Result: PASS**

## Changes after import

Commit `f07febb` (*docs: point links at the consolidated repositories*) rewrote links to the deleted repositories so they point at their new folders: URLs and CI badges, clone commands with the `cd`/`cp` lines after them, and repository paths that depend on the repository root (Jenkins Script Path, PDF generator base URLs, Action `uses:` path). No other content changed. Files touched (1):

- `mysql-snowflake-pipeline/README.md`

## Notes

- CI: one root workflow per folder (path filter + working directory). Originals untouched inside each folder.

## After your review

- [x] Links and CI badges point at the consolidated repositories (link-fix commit, see *Changes after import*).
- [x] Old GitHub repositories deleted (2026-12-07).
- [ ] Remove or archive the old local folders in `C:\Sunil\my_github`.
