-- An order timestamp after its extraction time indicates clock skew or bad source data.
select order_id, ordered_at, _airbyte_extracted_at
from {{ ref('stg_orders') }}
where ordered_at > _airbyte_extracted_at
