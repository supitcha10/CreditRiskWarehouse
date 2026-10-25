{#-
  [คนที่ 4] INPUT: สินเชื่อ 1 แถว = 1 สัญญา
  สัญญากับคนที่ 3 (accumulating snapshot ของสินเชื่อ):
    loan_id, account_id, loan_date, amount, duration, payments, status (A/B/C/D)
-#}

{% if var('use_stubs', true) %}

select
    {{ clean_num('loan_id') }}::bigint     as loan_id,
    {{ clean_num('account_id') }}::bigint  as account_id,
    {{ parse_cz_date('date') }}               as loan_date,
    {{ clean_num('amount') }}              as amount,
    {{ clean_num('duration') }}::int       as duration,
    {{ clean_num('payments') }}            as payments,
    {{ clean_text('status') }}             as status
from {{ source('raw_files', 'loan') }}

{% else %}

select
    loan_id,
    account_id,
    loan_date,
    amount,
    duration,
    payments,
    status
from {{ ref('fct_loan_lifecycle') }}   -- TODO: ชื่อตาราง/คอลัมน์ตามที่ตกลงกับคนที่ 3

{% endif %}
