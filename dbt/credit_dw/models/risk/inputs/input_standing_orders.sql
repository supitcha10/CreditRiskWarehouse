{#-
  [คนที่ 4] INPUT: คำสั่งโอนประจำ 1 แถว = 1 คำสั่ง
  สัญญากับคนที่ 3 (standing order fact): order_id, account_id, amount, k_symbol
  หมายเหตุ: ไฟล์ order ไม่มีวันที่ → เป็นภาพ ณ ปลายปี 1998 (S10 เป็นค่าประมาณ)
-#}

{% if var('use_stubs', true) %}

select
    {{ clean_num('order_id') }}::bigint    as order_id,
    {{ clean_num('account_id') }}::bigint  as account_id,
    {{ clean_num('amount') }}              as amount,
    {{ clean_text('k_symbol') }}           as k_symbol
from {{ source('raw_files', 'order') }}

{% else %}

select
    order_id,
    account_id,
    amount,
    k_symbol
from {{ ref('fct_standing_order') }}   -- TODO: ชื่อตาราง/คอลัมน์ตามที่ตกลงกับคนที่ 3

{% endif %}
