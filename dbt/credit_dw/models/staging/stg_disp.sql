-- 1 แถว = สิทธิ์ของลูกค้า 1 คนบนบัญชี 1 บัญชี (5,369)
with src as (select * from {{ source('raw', 'disp') }})
select
    nullif(trim(disp_id), '')::int     as disp_id,
    nullif(trim(client_id), '')::int   as client_id,
    nullif(trim(account_id), '')::int  as account_id,
    upper(trim(type))                  as disp_type      -- OWNER / DISPONENT
from src
