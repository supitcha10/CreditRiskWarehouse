-- 8 ภาค — ระดับบนของ hierarchy ภาค → เขต (snowflake)
select distinct
    {{ surrogate_key(['region_name']) }}  as region_sk,
    region_name
from {{ ref('stg_district') }}
