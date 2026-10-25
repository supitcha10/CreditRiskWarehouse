/*
  1 แถว = บัตร 1 ใบ (ออกให้ OWNER เท่านั้น · 1 บัญชีมีได้ไม่เกิน 1 ใบ)
  + แถวพิเศษ card_id = -1, card_type = 'none' สำหรับบัญชีที่ไม่มีบัตร
    fact ให้ใช้ coalesce(<card_sk ที่ join ได้>, surrogate_key(['-1'])) เพื่อให้ Q4 นับกลุ่ม "ไม่มีบัตร" ได้ด้วย
*/
select
    {{ surrogate_key(['c.card_id']) }}             as card_sk,
    c.card_id,
    c.disp_id,
    {{ surrogate_key(['d.account_id']) }}          as account_sk,
    {{ surrogate_key(['d.client_id']) }}           as client_sk,
    c.card_type,
    c.issued_date,
    to_char(c.issued_date, 'YYYYMMDD')::int        as issued_date_sk
from {{ ref('stg_card') }} c
join {{ ref('stg_disp') }} d using (disp_id)

union all

select
    {{ surrogate_key(["-1"]) }}, -1, null, null, null, 'none', null, null
