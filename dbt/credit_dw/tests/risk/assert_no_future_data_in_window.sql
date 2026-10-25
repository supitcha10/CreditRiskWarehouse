-- [คนที่ 4] กันข้อมูลรั่ว: รายการที่ใช้คำนวณ signal ต้องเกิดก่อนวันกู้เท่านั้น
select loan_id, trans_id, txn_date, loan_date
from {{ ref('int_loan_txn_window') }}
where txn_date >= loan_date
