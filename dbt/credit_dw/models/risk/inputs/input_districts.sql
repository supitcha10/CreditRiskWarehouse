{#-
  [คนที่ 4] INPUT: เขต 1 แถว = 1 เขต
  สัญญากับคนที่ 2 (dim_district): district_id, district_name, region,
    unemployment_rate_1995, unemployment_rate_1996
  (a12 มีค่า '?' บางเขต → null แล้วไปใช้ปี 1996 แทนใน signal)
-#}

{% if var('use_stubs', true) %}

select
    {{ clean_num('a1') }}::int     as district_id,
    {{ clean_text('a2') }}         as district_name,
    {{ clean_text('a3') }}         as region,
    {{ clean_num('a12') }}         as unemployment_rate_1995,
    {{ clean_num('a13') }}         as unemployment_rate_1996
from {{ source('raw_files', 'district') }}

{% else %}

select
    district_id,
    district_name,
    region,
    unemployment_rate_1995,
    unemployment_rate_1996
from {{ ref('dim_district') }}   -- TODO: ถ้าเป็น SCD2 ให้เลือกค่าตามวันกู้แทน

{% endif %}
