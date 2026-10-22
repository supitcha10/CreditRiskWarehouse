/*
  Risk tier ของแต่ละบัญชี ณ เดือน var('run_month') — ป้อนให้ snapshot snap_account_risk_tier
  ⚠️ กฎชั่วคราว จนกว่าคนที่ 4 จะส่งกฎจริง และคนที่ 3 จะทำ fct_account_month เสร็จ
     (ตอนนี้สรุปรายเดือนเองจาก stg_trans → เมื่อ fct_account_month พร้อม ให้เปลี่ยน CTE monthly ไปอ่านจากตารางนั้น)
     Red   = เดือนนั้นโดนดอกเบี้ยปรับ หรือยอดคงเหลือติดลบ
     Amber = มีสินเชื่ออยู่ และยอดต่ำสุดของเดือนต่ำกว่าค่างวด
     Green = อื่น ๆ
  บัญชีที่ไม่มีธุรกรรมในเดือนนั้นจะไม่อยู่ในผลลัพธ์ → snapshot เก็บ tier ล่าสุดไว้ตามเดิม
*/
{% set run_month = var('run_month') %}

with monthly as (
    select
        account_id,
        min(balance_after)                                     as min_balance,
        count(*) filter (where balance_after < 0)              as n_negative_balance,
        count(*) filter (where k_symbol_code = 'SANKC. UROK')  as n_sanction_interest
    from {{ ref('stg_trans') }}
    where trans_month = '{{ run_month }}'::date
    group by account_id
),
active_loan as (
    select account_id, monthly_payment
    from {{ ref('stg_loan') }}
    where loan_date < ('{{ run_month }}'::date + interval '1 month')
)
select
    m.account_id,
    case
        when m.n_sanction_interest > 0 or m.n_negative_balance > 0          then 'Red'
        when l.monthly_payment is not null and m.min_balance < l.monthly_payment then 'Amber'
        else 'Green'
    end                                                    as risk_tier,
    case
        when m.n_sanction_interest > 0  then 'sanction interest'
        when m.n_negative_balance > 0   then 'negative balance'
        when l.monthly_payment is not null and m.min_balance < l.monthly_payment then 'min balance below loan payment'
        else 'ok'
    end                                                    as tier_reason,
    m.min_balance,
    '{{ run_month }}'::date                                as as_of_month
from monthly m
left join active_loan l using (account_id)
