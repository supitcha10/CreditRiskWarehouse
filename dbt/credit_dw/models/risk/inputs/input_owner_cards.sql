{#-
  [คนที่ 4] INPUT: บัตรของเจ้าของบัญชี 1 แถว = 1 บัตร
  สัญญากับคนที่ 2 (dim_card + dim_disposition): card_id, account_id, card_type, card_issued_date
  เฉพาะผู้ถือสิทธิ์ประเภท OWNER
-#}

{% if var('use_stubs', true) %}

select
    {{ clean_num('c.card_id') }}::bigint      as card_id,
    {{ clean_num('d.account_id') }}::bigint   as account_id,
    {{ clean_text('c.type') }}                as card_type,
    {{ parse_cz_date('c.issued') }}              as card_issued_date
from {{ source('raw_files', 'card') }} c
join {{ source('raw_files', 'disp') }} d
  on {{ clean_num('c.disp_id') }} = {{ clean_num('d.disp_id') }}
where {{ clean_text('d.type') }} = 'OWNER'

{% else %}

select
    card_id,
    account_id,
    card_type,
    card_issued_date
from {{ ref('dim_card') }}   -- TODO: ชื่อตาราง/คอลัมน์ตามที่ตกลงกับคนที่ 2

{% endif %}
