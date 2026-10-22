-- 1 แถว = 1 บัญชี (4,500)
with src as (select * from {{ source('raw', 'account') }})
select
    nullif(trim(src.account_id), '')::int   as account_id,
    nullif(trim(src.district_id), '')::int  as district_id,
    nullif(trim(src.frequency), '')         as frequency_code,
    m.label_en                              as statement_frequency,
    {{ parse_yymmdd('src.date') }}          as open_date
from src
left join {{ ref('czech_code_map') }} m
       on m.column_name = 'frequency' and m.code = nullif(trim(src.frequency), '')
