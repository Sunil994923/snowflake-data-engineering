"""Generates the SnowMart sample dataset used by every POC.

Deterministic (fixed seed), so the expected outputs in each POC README stay valid.

    python scripts/generate_data.py
"""

import csv
import json
import random
from datetime import date, datetime, timedelta
from pathlib import Path

SEED = 2026
DATA = Path(__file__).resolve().parent.parent / "data"

FIRST = ["Aarav", "Diya", "Rohan", "Ananya", "Vikram", "Meera", "Arjun", "Priya", "Kiran", "Sneha",
         "Rahul", "Kavya", "Aditya", "Isha", "Nikhil", "Pooja", "Sanjay", "Lakshmi", "Varun", "Neha"]
LAST = ["Sharma", "Reddy", "Iyer", "Patel", "Nair", "Rao", "Gupta", "Menon", "Das", "Kumar"]
CITIES = {"NORTH": ["Delhi", "Chandigarh", "Jaipur"], "SOUTH": ["Hyderabad", "Bengaluru", "Chennai"],
          "EAST": ["Kolkata", "Bhubaneswar"], "WEST": ["Mumbai", "Pune", "Ahmedabad"]}
CATEGORIES = {"Electronics": (2500, 60000), "Home": (300, 8000), "Books": (150, 1200),
              "Sports": (400, 9000), "Grocery": (50, 900)}
STATUSES = ["COMPLETED"] * 14 + ["SHIPPED"] * 3 + ["CANCELLED", "RETURNED"]
CHANNELS = ["WEB"] * 5 + ["MOBILE"] * 4 + ["STORE"] * 3


def write_csv(path: Path, header: list[str], rows: list[list]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", newline="", encoding="utf-8") as fh:
        w = csv.writer(fh, lineterminator="\n")
        w.writerow(header)
        w.writerows(rows)
    print(f"{path.relative_to(DATA.parent)}: {len(rows)} rows")


def main() -> None:
    rng = random.Random(SEED)

    customers = []
    for cid in range(1, 201):
        region = rng.choice(list(CITIES))
        first, last = rng.choice(FIRST), rng.choice(LAST)
        customers.append([
            cid, first, last, f"{first.lower()}.{last.lower()}{cid}@example.com",
            f"+91-9{rng.randint(100000000, 999999999)}", rng.choice(CITIES[region]), region,
            (date(2025, 1, 1) + timedelta(days=rng.randint(0, 364))).isoformat(),
            rng.choices(["BRONZE", "SILVER", "GOLD"], weights=[6, 3, 1])[0],
        ])
    write_csv(DATA / "customers.csv",
              ["customer_id", "first_name", "last_name", "email", "phone", "city", "region",
               "signup_date", "loyalty_tier"], customers)

    products = []
    for pid in range(1, 31):
        category = list(CATEGORIES)[(pid - 1) % len(CATEGORIES)]
        low, high = CATEGORIES[category]
        products.append([pid, f"{category} Item {pid:02d}", category, rng.randint(low, high)])
    write_csv(DATA / "products.csv", ["product_id", "product_name", "category", "unit_price"], products)

    order_id = 100001
    for month in range(1, 7):
        rows = []
        for _ in range(rng.randint(300, 380)):
            product = rng.choice(products)
            ts = datetime(2026, month, rng.randint(1, 28), rng.randint(8, 22), rng.randint(0, 59))
            rows.append([order_id, rng.randint(1, 200), product[0], rng.randint(1, 4), product[3],
                         ts.strftime("%Y-%m-%d %H:%M:%S"), rng.choice(STATUSES), rng.choice(CHANNELS)])
            order_id += 1
        write_csv(DATA / "orders" / f"orders_2026_{month:02d}.csv",
                  ["order_id", "customer_id", "product_id", "quantity", "unit_price", "order_ts",
                   "status", "channel"], rows)

    # Deliberately broken extract for the error-handling exercises in POC 02.
    bad = [
        [200001, 5, 3, 2, 499, "2026-07-01 10:00:00", "COMPLETED", "WEB"],
        [200002, 9, 4, "two", 1299, "2026-07-01 11:00:00", "COMPLETED", "WEB"],          # non-numeric quantity
        [200003, 12, 7, 1, 899, "2026-13-45 09:00:00", "SHIPPED", "MOBILE"],             # invalid timestamp
        [200004, 15, 8, 1, 120, "2026-07-02 12:30:00", "COMPLETED"],                     # missing column
        [200005, 18, 9, 3, 75, "2026-07-02 13:45:00", "COMPLETED", "STORE"],
    ]
    write_csv(DATA / "bad" / "orders_with_errors.csv",
              ["order_id", "customer_id", "product_id", "quantity", "unit_price", "order_ts",
               "status", "channel"], bad)

    # Nested clickstream events (NDJSON) for POC 03.
    events = []
    for eid in range(1, 501):
        event_type = rng.choices(["page_view", "add_to_cart", "purchase"], weights=[6, 3, 1])[0]
        event = {
            "event_id": f"evt-{eid:05d}",
            "event_ts": datetime(2026, 6, rng.randint(1, 30), rng.randint(0, 23), rng.randint(0, 59),
                                 rng.randint(0, 59)).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "event_type": event_type,
            "user": {"customer_id": rng.randint(1, 200),
                     "device": {"type": rng.choice(["mobile", "desktop", "tablet"]),
                                "os": rng.choice(["android", "ios", "windows", "macos"])}},
            "page": rng.choice(["/home", "/search", "/product", "/cart", "/checkout"]),
        }
        if event_type != "page_view":
            event["items"] = [{"product_id": p[0], "qty": rng.randint(1, 3), "price": p[3]}
                              for p in rng.sample(products, rng.randint(1, 3))]
        events.append(event)
    path = DATA / "events" / "clickstream_2026_06.json"
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text("".join(json.dumps(e) + "\n" for e in events), encoding="utf-8", newline="\n")
    print(f"{path.relative_to(DATA.parent)}: {len(events)} events")


if __name__ == "__main__":
    main()
