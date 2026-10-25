{#-
  [คนที่ 4] Q2: อัตราว่างงาน vs อัตราหนี้เสีย รายเขต
  1 แถว = 1 เขต (district) ที่มีสินเชื่ออย่างน้อย 1 สัญญา
  region ใช้ทำ drill-down region → district ใน Metabase
  (ตอนต่อกับ dimension แบบ snowflake ของคนที่ 2 ให้เปลี่ยน input_districts เป็น dim ของคนที่ 2)
  หมายเหตุ: บางเขตมีสินเชื่อน้อย อัตราหนี้เสียจึงแกว่งง่าย ดู n_loans คู่กันเสมอ
-#}

with f as (
    select * from {{ ref('fct_loan_signals') }}
),

d as (
    select * from {{ ref('input_districts') }}
)

select
    d.district_id,
    d.district_name,
    d.region,
    d.unemployment_rate_1995,
    d.unemployment_rate_1996,
    count(*)                                                    as n_loans,
    count(*) filter (where f.is_bad)                            as n_bad,
    round(100.0 * count(*) filter (where f.is_bad) / count(*), 1) as bad_rate_pct,
    sum(f.amount)                                               as total_amount,
    sum(f.amount) filter (where f.is_bad)                       as bad_amount,
    round(avg(f.risk_score), 1)                                 as avg_risk_score,
    count(*) filter (where f.risk_grade in ('D', 'E'))          as n_grade_d_e
from f
join d on d.district_id = f.district_id
group by d.district_id, d.district_name, d.region, d.unemployment_rate_1995, d.unemployment_rate_1996
order by d.region, d.district_name
