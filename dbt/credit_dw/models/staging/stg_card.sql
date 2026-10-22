-- 1 แถว = บัตร 1 ใบ (892)
with src as (select * from {{ source('raw', 'card') }})
select
    nullif(trim(card_id), '')::int   as card_id,
    nullif(trim(disp_id), '')::int   as disp_id,
    lower(trim(type))                as card_type,       -- junior / classic / gold
    {{ parse_yymmdd('issued') }}     as issued_date
from src
