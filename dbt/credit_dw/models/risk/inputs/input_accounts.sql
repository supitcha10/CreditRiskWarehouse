{#- [คนที่ 4] INPUT: บัญชี 1 แถว = 1 บัญชี (จาก dim_account ของคนที่ 2) -#}
select
    account_id,
    district_id,
    open_date  as account_open_date
from {{ ref('dim_account') }}
