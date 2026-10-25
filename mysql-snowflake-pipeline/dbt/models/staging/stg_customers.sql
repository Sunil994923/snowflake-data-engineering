select
    cast(customer_id as integer)        as customer_id,
    lower(trim(email))                  as email,
    full_name,
    upper(country_code)                 as country_code,
    cast(created_at as timestamp)       as created_at,
    cast(updated_at as timestamp)       as updated_at,
    cast(_airbyte_extracted_at as timestamp) as _airbyte_extracted_at
from {{ source('raw', 'customers') }}
{{ latest_record('customer_id') }}
