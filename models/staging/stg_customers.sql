-- 정제 레이어: 컬럼명 표준화, 풀네임 파생.
-- materialization은 dbt_project.yml에서 view로 지정됨.
with src as (
    select * from {{ source('raw', 'raw_customers') }}
)

select
    id                                    as customer_id,
    first_name,
    last_name,
    first_name || ' ' || last_name        as full_name,
    lower(email)                          as email,
    cast(signup_date as date)             as signup_date
from src
