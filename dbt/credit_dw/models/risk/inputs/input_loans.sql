{#-
  [คนที่ 4] INPUT: สินเชื่อ 1 แถว = 1 สัญญา (จาก stg_loan ของคนที่ 2)
  TODO: เมื่อ fct_loan_lifecycle (คนที่ 3) พร้อม ให้เปลี่ยน ref มาที่ตารางนั้น
-#}
select
    loan_id,
    account_id,
    loan_date,
    amount,
    duration_months  as duration,
    monthly_payment  as payments,
    status
from {{ ref('stg_loan') }}
