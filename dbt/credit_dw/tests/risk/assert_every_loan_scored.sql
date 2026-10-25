-- [คนที่ 4] สินเชื่อทุกสัญญาต้องได้คะแนนและเกรดครบทุกหน้าต่าง (ไม่หายระหว่างทาง)
select l.loan_id, count(f.loan_id) as n_windows_scored
from {{ ref('input_loans') }} l
left join {{ ref('fct_loan_signals') }} f
  on f.loan_id = l.loan_id
 and f.risk_grade is not null
group by l.loan_id
having count(f.loan_id) <> {{ var('signal_windows', [3, 6, 12]) | length }}
