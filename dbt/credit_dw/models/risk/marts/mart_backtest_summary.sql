{#-
  [คนที่ 4] สรุปผล backtest ต่อช่วงข้อมูล (ใช้ตอบ KPI R006 / R007)
  R006 capture_top20_pct : กลุ่มคะแนนสูงสุด 20% จับหนี้เสียได้กี่ % ของหนี้เสียทั้งหมด
  R007 lift_top20        : อัตราหนี้เสียของกลุ่มบนสุด 20% ÷ อัตราหนี้เสียเฉลี่ย
  เรียงคะแนนจากมากไปน้อย ถ้าคะแนนเท่ากันเรียงตาม loan_id
-#}

with f as (
    select * from {{ ref('fct_loan_signals') }} where is_main_window
),

periods as (
    select 'all' as backtest_period, f.* from f
    union all
    select case when loan_year <= {{ var('train_end_year', 1996) }} then 'train' else 'test' end, f.* from f
),

ranked as (
    select
        backtest_period,
        loan_id,
        is_bad,
        row_number() over (partition by backtest_period order by risk_score desc, loan_id) as score_rank,
        count(*)     over (partition by backtest_period)                                  as n_period
    from periods
),

agg as (
    select
        backtest_period,
        count(*)                                                       as n_loans,
        count(*) filter (where is_bad)                                 as n_bad,
        count(*) filter (where score_rank <= n_period * 0.2)           as n_top20,
        count(*) filter (where is_bad and score_rank <= n_period * 0.2) as n_bad_top20
    from ranked
    group by backtest_period
)

select
    backtest_period,
    n_loans,
    n_bad,
    round(100.0 * n_bad / n_loans, 1)                                       as base_bad_rate_pct,
    n_top20,
    n_bad_top20,
    round(100.0 * n_bad_top20 / nullif(n_bad, 0), 1)                         as capture_top20_pct,
    round((n_bad_top20::numeric / n_top20) / nullif(n_bad::numeric / n_loans, 0), 2) as lift_top20
from agg
order by case backtest_period when 'all' then 1 when 'train' then 2 else 3 end
