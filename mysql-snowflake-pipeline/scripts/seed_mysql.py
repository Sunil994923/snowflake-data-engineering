"""Loads the sample CSVs into the MySQL `shop` database.

MySQL holds current state, so only the latest version of each record is inserted; the change
history reaches Snowflake through Airbyte CDC as the data changes afterwards.

    pip install pymysql
    python scripts/seed_mysql.py          # MYSQL_HOST / MYSQL_PORT / MYSQL_ROOT_PASSWORD override defaults
"""

import csv
import os
from pathlib import Path

import pymysql

DATA = Path(__file__).resolve().parent.parent / "data" / "raw"
TABLES = {"customers": "customer_id", "products": "product_id", "orders": "order_id",
          "order_items": "order_item_id"}  # insertion order respects foreign keys
AIRBYTE_COLUMNS = ("_airbyte_raw_id", "_airbyte_extracted_at")
BOOLEANS = {"True": 1, "False": 0}


def latest_rows(table: str, key: str) -> list[dict]:
    latest: dict[str, dict] = {}
    with (DATA / f"{table}.csv").open(encoding="utf-8") as fh:
        for row in csv.DictReader(fh):
            current = latest.get(row[key])
            if current is None or row.get("updated_at", "") >= current.get("updated_at", ""):
                latest[row[key]] = {k: BOOLEANS.get(v, v) for k, v in row.items() if k not in AIRBYTE_COLUMNS}
    return list(latest.values())


def main() -> None:
    con = pymysql.connect(host=os.environ.get("MYSQL_HOST", "127.0.0.1"),
                          port=int(os.environ.get("MYSQL_PORT", "3306")), user="root",
                          password=os.environ.get("MYSQL_ROOT_PASSWORD", "root_local_only"), database="shop")
    with con, con.cursor() as cur:
        for table, key in TABLES.items():
            rows = latest_rows(table, key)
            columns = list(rows[0])
            cur.executemany(
                f"INSERT INTO {table} ({', '.join(columns)}) VALUES ({', '.join(['%s'] * len(columns))})",
                [list(r.values()) for r in rows],
            )
            print(f"{table}: {len(rows)} rows")
        con.commit()


if __name__ == "__main__":
    main()
