-- [คนที่ 4] สินเชื่อทุกสัญญาต้องได้คะแนนและเกรด (ไม่หายระหว่างทาง)
select l.loan_id
from {{ ref('input_loans') }} l
left join {{ ref('fct_loan_signals') }} f on f.loan_id = l.loan_id
where f.loan_id is null
   or f.risk_grade is null
