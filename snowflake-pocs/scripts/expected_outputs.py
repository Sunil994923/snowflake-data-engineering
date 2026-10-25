"""Computes the expected results quoted in the POC READMEs, using DuckDB on the same CSV/JSON files.

Use it to check your Snowflake results: the numbers must match exactly.

    pip install duckdb
    python scripts/expected_outputs.py
"""

from pathlib import Path

import duckdb

DATA = Path(__file__).resolve().parent.parent / "data"

QUERIES = {
    "POC 02 - rows loaded per file": """
        select regexp_extract(filename, 'orders_2026_\\d+\\.csv') as file, count(*) as rows_loaded
        from read_csv('{data}/orders/*.csv', filename = true) group by 1 order by 1""",
    "POC 02 - orders by status": """
        select status, count(*) as orders, sum(quantity * unit_price) as gross_amount
        from orders group by status order by orders desc""",
    "POC 02 - revenue by month (COMPLETED + SHIPPED)": """
        select strftime(order_ts, '%Y-%m') as order_month, count(*) as orders,
               sum(quantity * unit_price) as revenue
        from orders where status in ('COMPLETED', 'SHIPPED') group by 1 order by 1""",
    "POC 03 - events by type": """
        select event_type, count(*) as events from events group by 1 order by 2 desc""",
    "POC 03 - flattened cart/purchase items": """
        select e.event_type, count(*) as item_rows, sum(i.qty) as units, sum(i.qty * i.price) as amount
        from events e, unnest(e.items) as t(i) group by 1 order by 1""",
    "POC 03 - events by device type": """
        select "user".device.type as device_type, count(*) as events from events group by 1 order by 2 desc""",
    "POC 03 - add_to_cart items by product category": """
        select p.category, count(*) as cart_adds, sum(i.qty) as units
        from events e, unnest(e.items) as t(i) join products p on p.product_id = i.product_id
        where e.event_type = 'add_to_cart' group by 1 order by cart_adds desc, 1""",
    "POC 03 - funnel (distinct customers per event type)": """
        select event_type, count(distinct "user".customer_id) as customers, count(*) as events
        from events group by 1 order by events desc""",
    "POC 05 - DEV clone after deleting CANCELLED and tagging order_id < 100100": """
        select count(*) as orders, count(*) filter (where order_id < 100100) as test_rows
        from orders where status <> 'CANCELLED'""",
    "POC 06 - customers and revenue per region (what each regional analyst sees)": """
        select c.region, count(distinct c.customer_id) as customers, count(o.order_id) as orders,
               sum(o.quantity * o.unit_price) as revenue
        from customers c left join orders o on o.customer_id = c.customer_id
             and o.status in ('COMPLETED', 'SHIPPED')
        group by 1 order by 1""",
    "POC 08 - revenue by category (COMPLETED + SHIPPED)": """
        select p.category, count(*) as orders, sum(o.quantity * o.unit_price) as revenue
        from orders o join products p using (product_id)
        where o.status in ('COMPLETED', 'SHIPPED') group by 1 order by revenue desc""",
    "POC 08 - top 5 customers by lifetime revenue": """
        select o.customer_id, c.first_name || ' ' || c.last_name as customer_name, c.loyalty_tier,
               count(*) as orders, sum(o.quantity * o.unit_price) as lifetime_revenue
        from orders o join customers c using (customer_id)
        where o.status in ('COMPLETED', 'SHIPPED')
        group by all order by lifetime_revenue desc, o.customer_id limit 5""",
    "POC 08 - top 5 customers AFTER the three new orders": """
        select o.customer_id, c.first_name || ' ' || c.last_name as customer_name, c.loyalty_tier,
               count(*) as orders, sum(o.quantity * o.unit_price) as lifetime_revenue
        from orders_live o join customers c using (customer_id)
        where o.status in ('COMPLETED', 'SHIPPED')
        group by all order by lifetime_revenue desc, o.customer_id limit 5""",
    "POC 08 - revenue by category AFTER the three new orders": """
        select p.category, count(*) as orders, sum(o.quantity * o.unit_price) as revenue
        from orders_live o join products p using (product_id)
        where o.status in ('COMPLETED', 'SHIPPED') group by 1 order by revenue desc""",
}

# The three orders inserted in POC 08, step 2
NEW_ORDERS = """
    select * from orders union all select * from (values
        (300001, 137, 16, 4, 55016, timestamp '2026-07-01 10:00:00', 'COMPLETED', 'WEB'),
        (300002, 137, 16, 1, 55016, timestamp '2026-07-01 10:05:00', 'COMPLETED', 'MOBILE'),
        (300003,  52, 16, 2, 55016, timestamp '2026-07-01 11:00:00', 'CANCELLED', 'WEB'))"""


def main() -> None:
    con = duckdb.connect()
    con.execute(f"create view orders as select * from read_csv('{DATA}/orders/*.csv')")
    con.execute(f"create view customers as select * from read_csv('{DATA}/customers.csv')")
    con.execute(f"create view products as select * from read_csv('{DATA}/products.csv')")
    con.execute(f"create view orders_live as {NEW_ORDERS}")
    con.execute(f"create view events as select * from read_json('{DATA}/events/*.json', format='newline_delimited')")
    for title, sql in QUERIES.items():
        rel = con.execute(sql.format(data=DATA))
        cols = [d[0] for d in rel.description]
        rows = rel.fetchall()
        print(f"\n### {title}\n")
        print("| " + " | ".join(c.upper() for c in cols) + " |")
        print("|" + "---|" * len(cols))
        for r in rows:
            print("| " + " | ".join(str(v) for v in r) + " |")


if __name__ == "__main__":
    main()
