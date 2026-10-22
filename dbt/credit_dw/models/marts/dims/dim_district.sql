/*
  dim_district — Snowflake (→ dim_region) + SCD Type 2 จากข้อมูลจริง
  1 เขต = 2 เวอร์ชัน: สถิติปี 1995 และปี 1996 (อัตราว่างงาน, อาชญากรรม)
    - เวอร์ชัน 1995 ใช้กับเหตุการณ์ 1993-01-01 → 1995-12-31 (ข้อมูลเก่าสุดที่มี)
    - เวอร์ชัน 1996 ใช้กับเหตุการณ์ 1996-01-01 → 9999-12-31 (is_current)
  fact ต้อง join แบบ point-in-time:  on d.district_id = x.district_id and x.event_date between d.valid_from and d.valid_to
  Jesenik (69) ไม่มีข้อมูลปี 95 → ใช้ค่าปี 96 แทน และติด is_imputed = true
*/
with d as (select * from {{ ref('stg_district') }}),
versions as (
    select district_id, 1995 as stat_year,
           coalesce(unemployment_95, unemployment_96) as unemployment_rate,
           coalesce(crimes_95, crimes_96)             as crimes,
           (unemployment_95 is null or crimes_95 is null) as is_imputed,
           date '1993-01-01' as valid_from, date '1995-12-31' as valid_to
    from d
    union all
    select district_id, 1996, unemployment_96, crimes_96, false,
           date '1996-01-01', date '9999-12-31'
    from d
)
select
    {{ surrogate_key(['v.district_id', 'v.valid_from']) }}  as district_sk,
    v.district_id,                                           -- durable key (ใช้หาเวอร์ชัน)
    r.region_sk,
    d.district_name,
    d.region_name,
    d.inhabitants,
    d.n_cities,
    d.urban_ratio,
    d.avg_salary,
    d.entrepreneurs_per_1000,
    v.stat_year::smallint                                    as stat_year,
    v.unemployment_rate,
    v.crimes,
    round(v.crimes * 1000.0 / nullif(d.inhabitants, 0), 2)   as crimes_per_1000,
    v.is_imputed,
    v.valid_from,
    v.valid_to,
    v.valid_to = date '9999-12-31'                           as is_current
from versions v
join d using (district_id)
join {{ ref('dim_region') }} r on r.region_name = d.region_name
