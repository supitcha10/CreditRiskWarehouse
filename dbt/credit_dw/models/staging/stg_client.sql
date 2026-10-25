-- 1 แถว = 1 ลูกค้า (5,369) — decode เพศ + วันเกิดจาก birth_number
with src as (select * from {{ source('raw', 'client') }})
select
    nullif(trim(client_id), '')::int     as client_id,
    trim(birth_number)                   as birth_number,
    {{ birth_gender('birth_number') }}   as gender,
    {{ birth_date('birth_number') }}     as birth_date,
    nullif(trim(district_id), '')::int   as district_id
from src
