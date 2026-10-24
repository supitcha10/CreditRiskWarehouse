-- Bridge M:N บัญชี ↔ ลูกค้า (จาก disp) · ทุกบัญชีมี OWNER 1 คน + DISPONENT 0–1 คน
-- weight รวมต่อบัญชี = 1 → ใช้ถ่วงเวลานับต่อหัวลูกค้าโดยไม่นับยอดซ้ำ
select
    {{ surrogate_key(['d.account_id']) }}                       as account_sk,
    {{ surrogate_key(['d.client_id']) }}                        as client_sk,
    d.disp_id,
    d.disp_type                                                 as role,
    d.disp_type = 'OWNER'                                       as is_owner,
    1.0 / count(*) over (partition by d.account_id)             as weight
from {{ ref('stg_disp') }} d
