-- 1 แถว = ธุรกรรม 1 รายการ (1,056,320)
with src as (
    select
        nullif(trim(trans_id), '')::int     as trans_id,
        nullif(trim(account_id), '')::int   as account_id,
        {{ parse_yymmdd('date') }}          as trans_date,
        nullif(trim(type), '')              as type_code,
        nullif(trim(operation), '')         as operation_code,
        nullif(trim(k_symbol), '')          as k_symbol_code,
        nullif(trim(amount), '')::numeric(14,2)   as amount,
        nullif(trim(balance), '')::numeric(14,2)  as balance_after,
        nullif(trim(bank), '')              as partner_bank,
        nullif(trim(account), '')           as partner_account
    from {{ source('raw', 'trans') }}
),
code_map as (select * from {{ ref('czech_code_map') }})
select
    src.trans_id,
    src.account_id,
    src.trans_date,
    date_trunc('month', src.trans_date)::date   as trans_month,
    src.type_code,
    t.label_en                                   as trans_type,
    src.operation_code,
    o.label_en                                   as operation,
    src.k_symbol_code,
    k.label_en                                   as k_symbol,
    src.amount,
    case when src.type_code = 'PRIJEM' then src.amount else -src.amount end as signed_amount,
    src.balance_after,
    src.partner_bank,
    src.partner_account
from src
left join code_map t on t.column_name = 'type'      and t.code = src.type_code
left join code_map o on o.column_name = 'operation' and o.code = src.operation_code
left join code_map k on k.column_name = 'k_symbol'  and k.code = src.k_symbol_code
