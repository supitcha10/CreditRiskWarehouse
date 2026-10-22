-- 1 แถว = คำสั่งโอนเงินประจำ 1 รายการ (6,471)
with src as (select * from {{ source('raw', 'order') }})
select
    nullif(trim(src.order_id), '')::int          as order_id,
    nullif(trim(src.account_id), '')::int        as account_id,
    nullif(trim(src.bank_to), '')                as bank_to,
    nullif(trim(src.account_to), '')             as account_to,
    nullif(trim(src.amount), '')::numeric(14,2)  as amount,
    nullif(trim(src.k_symbol), '')               as k_symbol_code,
    m.label_en                                   as k_symbol
from src
left join {{ ref('czech_code_map') }} m
       on m.column_name = 'k_symbol' and m.code = nullif(trim(src.k_symbol), '')
