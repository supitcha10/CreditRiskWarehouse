{#-
  [คนที่ 4] INPUT: รายการเงินเข้าออก 1 แถว = 1 transaction
  ─────────────────────────────────────────────────────────
  สัญญากับคนที่ 3 (คอลัมน์ที่ต้องได้):
    trans_id, account_id, txn_date, txn_type, operation, k_symbol,
    amount (บวกเสมอ), signed_amount (+เข้า / -ออก), balance (ยอดหลังรายการ)
  use_stubs = true  → อ่านจากไฟล์ดิบ trans
  use_stubs = false → อ่านจาก fct_transaction ของคนที่ 3 (แก้ชื่อคอลัมน์ด้านล่างให้ตรงที่ตกลง)
-#}

{% if var('use_stubs', true) %}

select
    {{ clean_num('trans_id') }}::bigint          as trans_id,
    {{ clean_num('account_id') }}::bigint        as account_id,
    {{ parse_cz_date('date') }}                     as txn_date,
    {{ clean_text('type') }}                     as txn_type,
    {{ clean_text('operation') }}                as operation,
    {{ clean_text('k_symbol') }}                 as k_symbol,
    {{ clean_num('amount') }}                    as amount,
    case when {{ clean_text('type') }} = 'PRIJEM'
         then {{ clean_num('amount') }}
         else -{{ clean_num('amount') }}
    end                                          as signed_amount,
    {{ clean_num('balance') }}                   as balance
from {{ source('raw_files', 'trans') }}

{% else %}

select
    trans_id,
    account_id,
    txn_date,
    txn_type,
    operation,
    k_symbol,
    amount,
    signed_amount,
    balance
from {{ ref('fct_transaction') }}   -- TODO: ชื่อตาราง/คอลัมน์ตามที่ตกลงกับคนที่ 3

{% endif %}
