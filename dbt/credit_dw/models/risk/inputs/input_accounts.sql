{#-
  [คนที่ 4] INPUT: บัญชี 1 แถว = 1 บัญชี
  สัญญากับคนที่ 2 (dim_account): account_id, district_id, account_open_date
-#}

{% if var('use_stubs', true) %}

select
    {{ clean_num('account_id') }}::bigint   as account_id,
    {{ clean_num('district_id') }}::int     as district_id,
    {{ parse_cz_date('date') }}                as account_open_date
from {{ source('raw_files', 'account') }}

{% else %}

select
    account_id,
    district_id,
    account_open_date
from {{ ref('dim_account') }}   -- TODO: ถ้าเป็น SCD2 ให้กรองเฉพาะแถวปัจจุบัน

{% endif %}
