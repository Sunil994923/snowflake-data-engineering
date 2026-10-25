select
    cast(order_id as integer)           as order_id,
    cast(customer_id as integer)        as customer_id,
    lower(status)                       as status,
    upper(currency)                     as currency,
    cast(created_at as timestamp)       as ordered_at,
    cast(updated_at as timestamp)       as updated_at,
    cast(_airbyte_extracted_at as timestamp) as _airbyte_extracted_at
from {{ source('raw', 'orders') }}
{{ latest_record('order_id') }}
