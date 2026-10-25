/*
  Junk dimension: ทุกคู่ type × operation × k_symbol ที่มีจริง (จากธุรกรรม + คำสั่งโอนประจำ)
  flag สำหรับสัญญาณ:
    is_income           (S05/S06) เงินเข้าจากภายนอก — ไม่นับดอกเบี้ยที่ธนาคารจ่าย (ทุกบัญชีได้ทุกเดือน)
    is_bank_interest              ดอกเบี้ยรับจากธนาคาร (UROK)
    is_cash_withdrawal  (S07)     ถอนเงินสด/ถอนด้วยบัตรของลูกค้าเอง — ไม่นับค่าธรรมเนียม/ดอกเบี้ยปรับ/จ่ายบิล
                                  ที่ธนาคารบันทึกเป็น operation VYBER (มี k_symbol กำกับ)
    is_penalty          (S02)     ดอกเบี้ยปรับเพราะยอดติดลบ (SANKC. UROK)
    is_loan_payment               ผ่อนสินเชื่อ (UVER) → งวดที่จ่ายจริงใน fct_loan_lifecycle
  fact ใช้ key เดียวกัน: surrogate_key(['type_code', 'operation_code', 'k_symbol_code'])
  คำสั่งโอนประจำ (order) ทุกรายการเป็นการโอนออกไปธนาคารอื่น → VYDAJ + PREVOD NA UCET
*/
with combos as (
    select distinct type_code, operation_code, k_symbol_code from {{ ref('stg_trans') }}
    union
    select distinct 'VYDAJ', 'PREVOD NA UCET', k_symbol_code from {{ ref('stg_order') }}
),
m as (select * from {{ ref('czech_code_map') }})
select
    {{ surrogate_key(['c.type_code', 'c.operation_code', 'c.k_symbol_code']) }} as trans_type_sk,
    c.type_code,
    c.operation_code,
    c.k_symbol_code,
    t.label_en   as trans_type,
    o.label_en   as operation,
    k.label_en   as k_symbol,
    concat_ws(' · ', t.label_en, o.label_en, k.label_en)          as description,
    coalesce(t.is_income, false) and c.k_symbol_code is distinct from 'UROK'          as is_income,
    c.k_symbol_code is not distinct from 'UROK'                                         as is_bank_interest,
    (coalesce(t.is_cash_withdrawal, false) or coalesce(o.is_cash_withdrawal, false))
        and c.k_symbol_code is null                                                     as is_cash_withdrawal,
    coalesce(k.is_penalty, false)                                 as is_penalty,
    coalesce(k.is_loan_payment, false)                            as is_loan_payment
from combos c
left join m t on t.column_name = 'type'      and t.code = c.type_code
left join m o on o.column_name = 'operation' and o.code = c.operation_code
left join m k on k.column_name = 'k_symbol'  and k.code = c.k_symbol_code
