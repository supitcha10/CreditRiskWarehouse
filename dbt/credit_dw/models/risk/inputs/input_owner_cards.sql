{#-
  [คนที่ 4] INPUT: บัตร 1 แถว = 1 บัตร (dim_card ของคนที่ 2 — ออกให้ OWNER เท่านั้น)
  ตัดแถว 'none' (unknown member) ออก
-#}
select
    c.card_id,
    a.account_id,
    c.card_type,
    c.issued_date  as card_issued_date
from {{ ref('dim_card') }} c
join {{ ref('dim_account') }} a on a.account_sk = c.account_sk
where c.card_id is not null
