with order_stats as (
    select
        customer_id,
        count(*)                                                    as order_count,
        sum(case when is_revenue then order_amount else 0 end)      as lifetime_revenue,
        min(ordered_at)                                             as first_ordered_at,
        max(ordered_at)                                             as last_ordered_at
    from {{ ref('fct_orders') }}
    group by customer_id
)

select
    c.customer_id,
    c.email,
    c.full_name,
    c.country_code,
    c.created_at,
    coalesce(s.order_count, 0)                                  as order_count,
    cast(coalesce(s.lifetime_revenue, 0) as decimal(12, 2))     as lifetime_revenue,
    s.first_ordered_at,
    s.last_ordered_at,
    case
        when coalesce(s.order_count, 0) = 0 then 'prospect'
        when s.order_count = 1 then 'new'
        when s.order_count < 8 then 'returning'
        else 'loyal'
    end                                                         as customer_segment
from {{ ref('stg_customers') }} c
left join order_stats s on s.customer_id = c.customer_id
