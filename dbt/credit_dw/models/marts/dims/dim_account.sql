-- 1 แถว = 1 บัญชี · district_id เป็น durable key (ไปหาเวอร์ชันของ dim_district ตามวันที่ของเหตุการณ์)
select
    {{ surrogate_key(['a.account_id']) }}       as account_sk,
    a.account_id,
    a.district_id,
    a.frequency_code,
    a.statement_frequency,
    a.open_date,
    to_char(a.open_date, 'YYYYMMDD')::int       as open_date_sk
from {{ ref('stg_account') }} a
