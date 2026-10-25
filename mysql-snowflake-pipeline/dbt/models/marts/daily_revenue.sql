select
    order_date,
    currency,
    count(*)                                                        as orders,
    count(distinct customer_id)                                     as customers,
    cast(sum(order_amount) as decimal(14, 2))                       as revenue,
    cast(sum(order_amount) / nullif(count(*), 0) as decimal(12, 2)) as average_order_value
from {{ ref('fct_orders') }}
where is_revenue
group by order_date, currency
