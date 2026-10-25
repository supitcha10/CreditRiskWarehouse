{#-
  [คนที่ 4] Q1: เทียบสัญญาณแต่ละตัว ระหว่างสินเชื่อกลุ่มดี (A/C) กับกลุ่มมีปัญหา (B/D)
  1 แถว = 1 สัญญาณ × 1 กลุ่ม  (หน้าต่างหลัก 6 เดือน)
  triggered_pct = % ของสินเชื่อในกลุ่มที่สัญญาณนี้ "ติด" (ได้แต้ม > 0)
  ค่ากลาง/ควอร์ไทล์ ใช้ดูว่าการกระจายของสองกลุ่มต่างกันแค่ไหน
-#}

with p as (
    select *
    from {{ ref('int_loan_signal_points') }}
    where window_months = {{ var('signal_window_months', 6) }}
),

f as (
    select loan_id, is_bad
    from {{ ref('fct_loan_signals') }}
    where is_main_window
)

select
    p.signal_code,
    p.signal_name,
    case when f.is_bad then 'problem (B/D)' else 'good (A/C)' end         as loan_group,
    count(*)                                                                 as n_loans,
    count(p.signal_value)                                                    as n_with_value,
    round(avg(p.signal_value), 4)                                            as avg_value,
    round(percentile_cont(0.25) within group (order by p.signal_value)::numeric, 4) as p25_value,
    round(percentile_cont(0.50) within group (order by p.signal_value)::numeric, 4) as median_value,
    round(percentile_cont(0.75) within group (order by p.signal_value)::numeric, 4) as p75_value,
    count(*) filter (where p.points > 0)                                     as n_triggered,
    round(100.0 * count(*) filter (where p.points > 0) / count(*), 1)        as triggered_pct,
    round(avg(p.points), 2)                                                  as avg_points
from p
join f on f.loan_id = p.loan_id
group by p.signal_code, p.signal_name, f.is_bad
order by p.signal_code, loan_group
