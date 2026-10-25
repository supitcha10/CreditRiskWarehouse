{#-
  [คนที่ 4] คะแนนและเกรดของสินเชื่อ แยกตามหน้าต่าง (3 / 6 / 12 เดือน)
  1 แถว = 1 สินเชื่อ × 1 หน้าต่าง
  ใช้เทียบว่าดูย้อนหลังกี่เดือนแล้วจับหนี้เสียได้ดีที่สุด (Q5)
  ใช้กฎแต้มและช่วงเกรดชุดเดียวกันทุกหน้าต่าง
-#}

with v as (
    select window_months, loan_id, loan_year, amount, status, is_bad
    from {{ ref('int_loan_signal_values') }}
),

s as (
    select window_months, loan_id, sum(points) as risk_score
    from {{ ref('int_loan_signal_points') }}
    group by window_months, loan_id
)

select
    v.window_months,
    v.loan_id,
    v.loan_year,
    v.amount,
    v.status,
    v.is_bad,
    s.risk_score,
    b.risk_grade
from v
join s
  on s.loan_id = v.loan_id
 and s.window_months = v.window_months
left join {{ ref('risk_grade_bands') }} b
  on s.risk_score between b.min_score and b.max_score
