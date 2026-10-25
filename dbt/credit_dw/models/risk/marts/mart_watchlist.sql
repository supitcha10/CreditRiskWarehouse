{#-
  [คนที่ 4] Watchlist (Q7): สินเชื่อที่ยังจ่ายปกติ (สถานะ C) แต่ได้เกรดเสี่ยง (D–E)
  1 แถว = 1 สินเชื่อที่ควรเฝ้าดู (เกรดจากหน้าต่างหลัก)
  reason_1..3   = 3 เหตุผลหลัก (สัญญาณที่ให้แต้มมากที่สุด) ตามแผน Q7
  score_reasons = แต้มทุกสัญญาณ เรียงจากมากไปน้อย
  outstanding_amount = ยอดคงค้าง ณ วันสุดท้ายของข้อมูล = amount − ค่างวด × จำนวนงวดที่จ่ายแล้ว
    (นับงวดจากรายการ k_symbol 'UVER' หลังวันกู้ · ใน Berka amount = ค่างวด × duration)
    ใช้ข้อมูลหลังวันกู้ได้ เพราะเป็นมุมมอง "วันนี้" ของทีมสินเชื่อ ไม่ใช่สัญญาณที่ใช้ให้คะแนน
  KPI R008 = sum(amount) · มูลค่าคงค้างรวม (Q7) = sum(outstanding_amount)
-#}

{%- set statuses = var('watchlist_status', ['C']) -%}
{%- set grades   = var('watchlist_grades', ['D', 'E']) -%}

with f as (
    select *
    from {{ ref('fct_loan_signals') }}
    where is_main_window
      and status in ({% for s in statuses %}'{{ s }}'{% if not loop.last %}, {% endif %}{% endfor %})
      and risk_grade in ({% for g in grades %}'{{ g }}'{% if not loop.last %}, {% endif %}{% endfor %})
),

paid as (
    select f.loan_id, count(t.trans_id) as payments_made
    from f
    left join {{ ref('input_transactions') }} t
      on  t.account_id = f.account_id
      and t.txn_date >= f.loan_date
      and t.k_symbol = 'UVER'
    group by f.loan_id
)

select
    f.loan_id,
    f.account_id,
    f.district_id,
    f.loan_date,
    f.amount,
    f.duration,
    f.payments,
    p.payments_made,
    greatest(f.amount - f.payments * p.payments_made, 0) as outstanding_amount,
    f.status,
    f.risk_score,
    f.risk_grade,
    f.grade_label,
    f.reason_1,
    f.reason_2,
    f.reason_3,
    f.score_reasons,
    rank() over (order by f.risk_score desc, f.amount desc) as watch_priority
from f
join paid p on p.loan_id = f.loan_id
order by watch_priority
