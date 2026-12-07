select
    cast(product_id as integer)         as product_id,
    sku,
    product_name,
    lower(category)                     as category,
    cast(unit_price as decimal(12, 2))  as list_price,
    cast(is_active as boolean)          as is_active,
    cast(updated_at as timestamp)       as updated_at,
    cast(_airbyte_extracted_at as timestamp) as _airbyte_extracted_at
from {{ source('raw', 'products') }}
{{ latest_record('product_id') }}
