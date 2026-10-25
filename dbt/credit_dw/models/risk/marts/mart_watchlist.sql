{#-
  [คนที่ 4] Watchlist (Q7): สินเชื่อที่ยังจ่ายปกติ (สถานะ C) แต่ได้เกรดเสี่ยง (D–E)
  1 แถว = 1 สินเชื่อที่ควรเฝ้าดู
  reason_1..3   = 3 เหตุผลหลัก (สัญญาณที่ให้แต้มมากที่สุด) ตามแผน Q7
  score_reasons = แต้มทุกสัญญาณ เรียงจากมากไปน้อย
  KPI R008 = sum(amount) ของตารางนี้
-#}

{%- set statuses = var('watchlist_status', ['C']) -%}
{%- set grades   = var('watchlist_grades', ['D', 'E']) -%}

select
    loan_id,
    account_id,
    district_id,
    loan_date,
    amount,
    duration,
    payments,
    status,
    risk_score,
    risk_grade,
    grade_label,
    reason_1,
    reason_2,
    reason_3,
    score_reasons,
    rank() over (order by risk_score desc, amount desc) as watch_priority
from {{ ref('fct_loan_signals') }}
where status in ({% for s in statuses %}'{{ s }}'{% if not loop.last %}, {% endif %}{% endfor %})
  and risk_grade in ({% for g in grades %}'{{ g }}'{% if not loop.last %}, {% endif %}{% endfor %})
order by watch_priority
