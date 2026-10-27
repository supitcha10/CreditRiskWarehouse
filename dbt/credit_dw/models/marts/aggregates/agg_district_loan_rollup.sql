{{ config(materialized='table', schema='mart', tags=['role3']) }}
-- ตาราง roll-up district → region ตัวเดียวของทีม (รวมคอลัมน์ความเสี่ยงจาก agg_district_risk ของคนที่ 4 แล้ว)
with geography as (
    select * from {{ ref('dim_district') }}
    where date '{{ var("run_month") }}' between valid_from and valid_to
), loans as (
    select district_id, count(*) as n_loans,
        count(*) filter(where is_bad) as n_bad, sum(amount) as total_amount,
        coalesce(sum(amount) filter(where is_bad), 0) as bad_amount
    from {{ ref('fct_loan_lifecycle') }} group by district_id
), risk as (
    -- risk score หน้าต่างหลักของคนที่ 4 (เก็บเป็นผลรวม เพื่อเฉลี่ยใหม่ได้ถูกต้องตอน roll-up ขึ้น region)
    select district_id, count(*) as n_scored, sum(risk_score) as risk_score_sum,
        count(*) filter(where risk_grade in ('D', 'E')) as n_grade_d_e
    from {{ ref('fct_loan_signals') }} where is_main_window group by district_id
), rolled as (
    select g.region_name, g.district_id, grouping(g.district_id) as is_region,
        case when grouping(g.district_id)=0 then max(g.district_name) end as district_name,
        sum(g.inhabitants) as inhabitants,
        -- Cast before multiplication to avoid int4 overflow and integer division.
        sum(g.avg_salary::numeric * g.inhabitants) / nullif(sum(g.inhabitants), 0) as population_weighted_salary,
        sum(g.unemployment_rate * g.inhabitants) / nullif(sum(g.inhabitants), 0) as population_weighted_unemployment,
        sum(coalesce(l.n_loans, 0)) as n_loans, sum(coalesce(l.n_bad, 0)) as n_bad,
        sum(coalesce(l.total_amount, 0)) as total_amount, sum(coalesce(l.bad_amount, 0)) as bad_amount,
        sum(r.risk_score_sum) / nullif(sum(r.n_scored), 0) as avg_risk_score,
        sum(coalesce(r.n_grade_d_e, 0)) as n_grade_d_e
    from geography g left join loans l using(district_id) left join risk r using(district_id)
    group by grouping sets ((g.region_name, g.district_id), (g.region_name))
)
select {{ surrogate_key(['region_name', 'district_id', 'is_region']) }} as rollup_sk,
    date '{{ var("run_month") }}' as as_of_month,
    case when is_region=1 then 'region' else 'district' end as grain,
    *, 100.0 * n_bad / nullif(n_loans, 0) as bad_rate_pct
from rolled
