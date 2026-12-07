"""Loads data/raw/*.csv into a local DuckDB `raw` schema.

Stands in for the Airbyte MySQL -> Snowflake sync when running locally or in CI, so the same
dbt project can be built and tested without cloud credentials.

    python -m pipeline.load_raw [--db warehouse.duckdb] [--data data/raw]
"""

import argparse
from pathlib import Path

import duckdb

ROOT = Path(__file__).resolve().parent.parent
TABLES = ("customers", "products", "orders", "order_items")


def load(db_path: Path, data_dir: Path) -> dict[str, int]:
    counts: dict[str, int] = {}
    with duckdb.connect(str(db_path)) as con:
        con.execute("create schema if not exists raw")
        for table in TABLES:
            csv_path = data_dir / f"{table}.csv"
            if not csv_path.exists():
                raise FileNotFoundError(f"Missing raw extract: {csv_path}")
            con.execute(
                f"create or replace table raw.{table} as "
                "select * from read_csv(?, header = true, auto_detect = true)",
                [str(csv_path)],
            )
            counts[table] = con.execute(f"select count(*) from raw.{table}").fetchone()[0]
    return counts


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--db", type=Path, default=ROOT / "warehouse.duckdb")
    parser.add_argument("--data", type=Path, default=ROOT / "data" / "raw")
    args = parser.parse_args()
    for table, count in load(args.db, args.data).items():
        print(f"raw.{table}: {count} rows")


if __name__ == "__main__":
    main()
