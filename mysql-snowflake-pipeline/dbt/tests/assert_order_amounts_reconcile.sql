-- Revenue must not be created or lost between the line level and the order level.
with line_total as (
    select sum(line_amount) as amount from {{ ref('stg_order_items') }}
),
order_total as (
    select sum(order_amount) as amount from {{ ref('fct_orders') }}
)
select l.amount as line_amount, o.amount as order_amount
from line_total l cross join order_total o
where l.amount <> o.amount
