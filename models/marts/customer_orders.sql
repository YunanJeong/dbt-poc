-- 마트 레이어: 고객 단위 주문 집계.
-- 'completed' 상태인 주문만 매출로 집계 (returned/pending 제외).
with customers as (
    select * from {{ ref('stg_customers') }}
),

orders as (
    select * from {{ ref('stg_orders') }}
),

completed as (
    select * from orders where status = 'completed'
),

agg as (
    select
        customer_id,
        count(*)                  as order_count,
        sum(amount)               as lifetime_value,
        min(order_date)           as first_order_date,
        max(order_date)           as last_order_date
    from completed
    group by customer_id
)

select
    c.customer_id,
    c.full_name,
    c.email,
    c.signup_date,
    coalesce(a.order_count, 0)        as order_count,
    coalesce(a.lifetime_value, 0)     as lifetime_value,
    a.first_order_date,
    a.last_order_date
from customers c
left join agg a using (customer_id)
