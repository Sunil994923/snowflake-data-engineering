-- Quantities and prices from the source must be positive.
select order_item_id, quantity, unit_price
from {{ ref('stg_order_items') }}
where quantity <= 0 or unit_price < 0
