-- [คนที่ 4] risk_score ต้องเท่ากับผลรวมแต้มรายสัญญาณ (อธิบายได้ทุกคะแนน) ทุกหน้าต่าง
select f.loan_id, f.window_months, f.risk_score, sum(p.points) as sum_points
from {{ ref('fct_loan_signals') }} f
join {{ ref('int_loan_signal_points') }} p
  on p.loan_id = f.loan_id
 and p.window_months = f.window_months
group by f.loan_id, f.window_months, f.risk_score
having f.risk_score <> sum(p.points)
