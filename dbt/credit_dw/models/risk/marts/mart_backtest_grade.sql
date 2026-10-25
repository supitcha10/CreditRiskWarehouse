{#-
  [คนที่ 4] Backtest รายเกรด: หนี้เสียจริงในแต่ละเกรด
  1 แถว = 1 ช่วงข้อมูล × 1 เกรด
  ช่วงข้อมูล: all (ทั้งหมด), train (กู้ ≤ train_end_year), test (กู้หลังจากนั้น)
  หนี้เสีย = status B (จบสัญญาแต่ไม่จ่าย) หรือ D (ยังไม่จบ แต่ค้างจ่าย)
-#}

with f as (
    select * from {{ ref('fct_loan_signals') }} where is_main_window
),

periods as (
    select 'all' as backtest_period, f.* from f
    union all
    select case when loan_year <= {{ var('train_end_year', 1996) }} then 'train' else 'test' end, f.* from f
)

select
    backtest_period,
    risk_grade,
    count(*)                                        as n_loans,
    count(*) filter (where is_bad)                  as n_bad,
    round(100.0 * count(*) filter (where is_bad) / count(*), 1) as bad_rate_pct,
    round(100.0 * count(*) / sum(count(*)) over (partition by backtest_period), 1) as share_of_loans_pct,
    min(risk_score)                                 as min_score,
    max(risk_score)                                 as max_score,
    sum(amount)                                     as total_amount
from periods
group by backtest_period, risk_grade
order by backtest_period, risk_grade
