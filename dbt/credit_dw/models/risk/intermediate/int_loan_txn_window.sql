{#-
  [คนที่ 4] รายการเงินของบัญชีที่กู้ เฉพาะช่วง N เดือนก่อนวันกู้
  คำนวณทุกหน้าต่างใน var signal_windows (ค่าเริ่มต้น 3 / 6 / 12 เดือน)
  1 แถว = 1 สินเชื่อ × 1 หน้าต่าง × 1 transaction
  กันข้อมูลรั่ว: ใช้เฉพาะรายการที่เกิด "ก่อน" วันกู้เท่านั้น
-#}

{%- set windows = var('signal_windows', [3, 6, 12]) -%}

with windows as (
    select unnest(array[{{ windows | join(', ') }}]) as window_months
),

loans as (
    select loan_id, account_id, loan_date
    from {{ ref('input_loans') }}
),

txns as (
    select *
    from {{ ref('input_transactions') }}
)

select
    wn.window_months,
    l.loan_id,
    l.account_id,
    l.loan_date,
    t.trans_id,
    t.txn_date,
    date_trunc('month', t.txn_date)::date   as txn_month,
    t.txn_type,
    t.operation,
    t.k_symbol,
    t.amount,
    t.signed_amount,
    t.balance
from loans l
cross join windows wn
join txns t
  on  t.account_id = l.account_id
  and t.txn_date <  l.loan_date
  and t.txn_date >= (l.loan_date - make_interval(months => wn.window_months))::date
