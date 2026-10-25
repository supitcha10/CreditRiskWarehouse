{#-
  [คนที่ 4] Q2: อัตราว่างงาน / รายได้ vs อัตราหนี้เสีย — roll-up district → region (ชื่อตามแผนหัวข้อ 6.3)
  1 แถว = 1 เขต (grain = 'district') หรือ 1 ภาค (grain = 'region') จาก GROUPING SETS
  ใช้ทำ drill-down region → district ใน Metabase · บางเขตมีสินเชื่อน้อย ดู n_loans คู่กันเสมอ
  เดิมชื่อ mart_district_risk — เปลี่ยนเป็นชื่อในแผนเพื่อไม่ให้คนที่ 3 ทำซ้ำ (ถ้าคนที่ 3 จะรับไปดูแลต่อ ย้ายไฟล์ได้เลย)
-#}

with f as (
    select * from {{ ref('fct_loan_signals') }} where is_main_window
),

d as (
    select
        district_id,
        max(district_name)                                         as district_name,
        max(region)                                                as region,
        max(avg_salary)                                            as avg_salary,
        max(unemployment_rate) filter (where stat_year = 1995)     as unemployment_rate_1995,
        max(unemployment_rate) filter (where stat_year = 1996)     as unemployment_rate_1996
    from {{ ref('input_districts') }}
    group by district_id
)

select
    case when grouping(d.district_id) = 1 then 'region' else 'district' end as grain,
    d.region,
    d.district_id,
    -- คุณสมบัติของเขต มีเฉพาะแถว grain = district
    case when grouping(d.district_id) = 0 then max(d.district_name) end          as district_name,
    case when grouping(d.district_id) = 0 then max(d.avg_salary) end             as avg_salary,
    case when grouping(d.district_id) = 0 then max(d.unemployment_rate_1995) end as unemployment_rate_1995,
    case when grouping(d.district_id) = 0 then max(d.unemployment_rate_1996) end as unemployment_rate_1996,
    count(*)                                                    as n_loans,
    count(*) filter (where f.is_bad)                            as n_bad,
    round(100.0 * count(*) filter (where f.is_bad) / count(*), 1) as bad_rate_pct,
    sum(f.amount)                                               as total_amount,
    sum(f.amount) filter (where f.is_bad)                       as bad_amount,
    round(avg(f.risk_score), 1)                                 as avg_risk_score,
    round(avg(f.s11_district_stress), 2)                        as avg_district_stress,
    count(*) filter (where f.risk_grade in ('D', 'E'))          as n_grade_d_e
from f
join d on d.district_id = f.district_id
group by grouping sets ((d.region, d.district_id), (d.region))
order by d.region, grain desc, d.district_id
