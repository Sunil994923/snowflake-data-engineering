with lines as (
    select
        order_id,
        count(*)          as line_count,
        sum(quantity)     as item_count,
        sum(line_amount)  as order_amount
    from {{ ref('stg_order_items') }}
    group by order_id
)

select
    o.order_id,
    o.customer_id,
    o.status,
    o.currency,
    o.ordered_at,
    cast(o.ordered_at as date)                                  as order_date,
    coalesce(l.line_count, 0)                                   as line_count,
    coalesce(l.item_count, 0)                                   as item_count,
    cast(coalesce(l.order_amount, 0) as decimal(12, 2))         as order_amount,
    o.status not in ('cancelled', 'refunded')                   as is_revenue
from {{ ref('stg_orders') }} o
left join lines l on l.order_id = o.order_id
