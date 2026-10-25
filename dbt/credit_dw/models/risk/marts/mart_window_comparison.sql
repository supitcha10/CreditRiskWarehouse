{#-
  [คนที่ 4] Q5: เทียบหน้าต่าง 3 / 6 / 12 เดือน — ดูย้อนหลังนานแค่ไหนจับหนี้เสียได้ดีที่สุด
  1 แถว = 1 หน้าต่าง
  capture_top20_pct : กลุ่มคะแนนสูงสุด 20% จับหนี้เสียได้กี่ % (R006)
  lift_top20        : อัตราหนี้เสียกลุ่มบนสุด 20% ÷ อัตราเฉลี่ย (R007)
  bad_rate_grade_a / e : อัตราหนี้เสียของเกรด A และ E (ยิ่งห่างกันยิ่งแยกได้ดี)
  is_main_window    : หน้าต่างที่ใช้ตัดเกรดจริงใน fct_loan_signals
-#}

with s as (
    select * from {{ ref('int_loan_window_scores') }}
),

ranked as (
    select
        s.*,
        row_number() over (partition by window_months order by risk_score desc, loan_id) as score_rank,
        count(*)     over (partition by window_months)                                  as n_window
    from s
)

select
    window_months,
    (window_months = {{ var('signal_window_months', 6) }})                          as is_main_window,
    count(*)                                                                         as n_loans,
    count(*) filter (where is_bad)                                                   as n_bad,
    count(*) filter (where is_bad and score_rank <= n_window * 0.2)                  as n_bad_top20,
    round(100.0 * count(*) filter (where is_bad and score_rank <= n_window * 0.2)
          / nullif(count(*) filter (where is_bad), 0), 1)                            as capture_top20_pct,
    round(
        (count(*) filter (where is_bad and score_rank <= n_window * 0.2)::numeric
            / nullif(count(*) filter (where score_rank <= n_window * 0.2), 0))
        / nullif(count(*) filter (where is_bad)::numeric / count(*), 0), 2)          as lift_top20,
    round(100.0 * count(*) filter (where is_bad and risk_grade = 'A')
          / nullif(count(*) filter (where risk_grade = 'A'), 0), 1)                  as bad_rate_grade_a_pct,
    round(100.0 * count(*) filter (where is_bad and risk_grade = 'E')
          / nullif(count(*) filter (where risk_grade = 'E'), 0), 1)                  as bad_rate_grade_e_pct,
    round(avg(risk_score), 1)                                                        as avg_risk_score
from ranked
group by window_months
order by window_months
