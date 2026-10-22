-- 1 แถว = สินเชื่อ 1 สัญญา (682) — บัญชีหนึ่งมีสินเชื่อได้ไม่เกิน 1 สัญญา
with src as (select * from {{ source('raw', 'loan') }})
select
    nullif(trim(loan_id), '')::int            as loan_id,
    nullif(trim(account_id), '')::int         as account_id,
    {{ parse_yymmdd('date') }}                as loan_date,
    nullif(trim(amount), '')::numeric(14,2)   as amount,
    nullif(trim(duration), '')::int           as duration_months,
    nullif(trim(payments), '')::numeric(14,2) as monthly_payment,
    upper(trim(status))                       as status,
    case upper(trim(status))
        when 'A' then 'finished - paid'
        when 'B' then 'finished - not paid'
        when 'C' then 'running - ok'
        when 'D' then 'running - in debt'
    end                                       as status_desc,
    upper(trim(status)) in ('B', 'D')         as is_bad,
    upper(trim(status)) in ('C', 'D')         as is_running
from src
