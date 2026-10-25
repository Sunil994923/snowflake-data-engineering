"""Generates deterministic sample data shaped like Airbyte's raw output.

Each table gets the Airbyte metadata columns (`_airbyte_raw_id`, `_airbyte_extracted_at`).
Some orders appear more than once, with a later `updated_at` and status, the way an
incremental CDC sync lands updates, so the staging models' de-duplication is exercised.

    python scripts/generate_sample_data.py            # writes data/raw/*.csv
"""

import csv
import random
import uuid
from datetime import UTC, datetime, timedelta
from decimal import Decimal
from pathlib import Path

SEED = 42
OUT = Path(__file__).resolve().parent.parent / "data" / "raw"
START = datetime(2026, 9, 1, tzinfo=UTC)

COUNTRIES = ["IN", "SG", "US", "GB", "DE", "AE"]
CATEGORIES = {"electronics": (50, 900), "books": (8, 40), "home": (15, 200), "sports": (10, 300)}
STATUS_FLOW = {"pending": "paid", "paid": "shipped", "shipped": "delivered"}


def ts(value: datetime) -> str:
    return value.strftime("%Y-%m-%d %H:%M:%S")


def write(name: str, rows: list[dict]) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    with (OUT / f"{name}.csv").open("w", newline="", encoding="utf-8") as fh:
        writer = csv.DictWriter(fh, fieldnames=list(rows[0]), lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)
    print(f"{name}: {len(rows)} rows")


def airbyte(rng: random.Random, extracted_at: datetime) -> dict:
    return {"_airbyte_raw_id": str(uuid.UUID(int=rng.getrandbits(128))),
            "_airbyte_extracted_at": ts(extracted_at)}


def main() -> None:
    rng = random.Random(SEED)
    sync_time = START + timedelta(days=30)

    customers = []
    for cid in range(1, 51):
        created = START + timedelta(days=rng.randint(0, 20), minutes=rng.randint(0, 1440))
        customers.append({"customer_id": cid, "email": f"customer{cid}@example.com",
                          "full_name": f"Customer {cid}", "country_code": rng.choice(COUNTRIES),
                          "created_at": ts(created), "updated_at": ts(created), **airbyte(rng, sync_time)})

    products = []
    for pid in range(1, 21):
        category = rng.choice(list(CATEGORIES))
        low, high = CATEGORIES[category]
        price = Decimal(rng.randint(low * 100, high * 100)) / 100
        products.append({"product_id": pid, "sku": f"{category[:3].upper()}-{pid:04d}",
                         "product_name": f"{category.title()} item {pid}", "category": category,
                         "unit_price": f"{price:.2f}", "is_active": rng.random() > 0.1,
                         "updated_at": ts(START), **airbyte(rng, sync_time)})

    orders, items, updates = [], [], []
    item_id = 1
    for oid in range(1, 301):
        created = START + timedelta(days=rng.randint(0, 28), minutes=rng.randint(0, 1440))
        status = rng.choices(["pending", "paid", "shipped", "cancelled"], weights=[1, 4, 3, 1])[0]
        order = {"order_id": oid, "customer_id": rng.randint(1, 50), "status": status,
                 "currency": "USD", "created_at": ts(created), "updated_at": ts(created),
                 **airbyte(rng, sync_time)}
        orders.append(order)
        for product in rng.sample(products, rng.randint(1, 4)):
            items.append({"order_item_id": item_id, "order_id": oid, "product_id": product["product_id"],
                          "quantity": rng.randint(1, 3), "unit_price": product["unit_price"],
                          **airbyte(rng, sync_time)})
            item_id += 1
        # ~15% of orders progress after the first sync and land again in the next incremental sync.
        if status in STATUS_FLOW and rng.random() < 0.15:
            changed = created + timedelta(days=1)
            updates.append({**order, "status": STATUS_FLOW[status], "updated_at": ts(changed),
                            **airbyte(rng, sync_time + timedelta(hours=6))})

    write("customers", customers)
    write("products", products)
    write("orders", orders + updates)
    write("order_items", items)


if __name__ == "__main__":
    main()
