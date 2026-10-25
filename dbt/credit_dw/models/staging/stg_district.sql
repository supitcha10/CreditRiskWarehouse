-- 1 แถว = 1 เขต (77) — เปลี่ยนชื่อ A1–A16 ให้อ่านออก, '?' → NULL
with src as (select * from {{ source('raw', 'district') }})
select
    nullif(trim(a1), '')::int                         as district_id,
    trim(a2)                                          as district_name,
    trim(a3)                                          as region_name,
    nullif(trim(a4), '')::int                         as inhabitants,
    nullif(trim(a5), '')::int                         as n_municipalities_lt_500,
    nullif(trim(a6), '')::int                         as n_municipalities_500_1999,
    nullif(trim(a7), '')::int                         as n_municipalities_2000_9999,
    nullif(trim(a8), '')::int                         as n_municipalities_ge_10000,
    nullif(trim(a9), '')::int                         as n_cities,
    nullif(trim(a10), '')::numeric(6,2)               as urban_ratio,
    nullif(trim(a11), '')::int                        as avg_salary,
    nullif(nullif(trim(a12), '?'), '')::numeric(6,2)  as unemployment_95,
    nullif(nullif(trim(a13), '?'), '')::numeric(6,2)  as unemployment_96,
    nullif(trim(a14), '')::int                        as entrepreneurs_per_1000,
    nullif(nullif(trim(a15), '?'), '')::int           as crimes_95,
    nullif(nullif(trim(a16), '?'), '')::int           as crimes_96
from src
