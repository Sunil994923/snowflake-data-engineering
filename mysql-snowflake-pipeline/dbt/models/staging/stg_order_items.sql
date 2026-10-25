-- Order lines are immutable in the source, so a plain dedupe on the key is enough.
select
    cast(order_item_id as integer)      as order_item_id,
    cast(order_id as integer)           as order_id,
    cast(product_id as integer)         as product_id,
    cast(quantity as integer)           as quantity,
    cast(unit_price as decimal(12, 2))  as unit_price,
    cast(quantity * unit_price as decimal(12, 2)) as line_amount
from {{ source('raw', 'order_items') }}
qualify row_number() over (partition by order_item_id order by _airbyte_extracted_at desc) = 1
