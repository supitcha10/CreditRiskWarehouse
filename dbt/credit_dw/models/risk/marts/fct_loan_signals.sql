{#-
  [คนที่ 4] ตารางหลักของคนที่ 4: สัญญาณ + แต้ม + Risk Score + Risk Grade ต่อสินเชื่อ
  1 แถว = 1 สินเชื่อ  (ใช้หน้าต่างหลัก var signal_window_months = 6 เดือน)
  คอลัมน์ที่ทีมตกลงแล้ว ห้ามเปลี่ยนชื่อ: risk_score, risk_grade (คนที่ 3 ใช้ทำ KPI)
  reason_1..3 = 3 สัญญาณที่ให้แต้มมากที่สุด (ใช้ใน watchlist / Q7)
-#}

{%- set main_window = var('signal_window_months', 6) -%}

with v as (
    select *
    from {{ ref('int_loan_signal_values') }}
    where window_months = {{ main_window }}
),

p as (
    select *
    from {{ ref('int_loan_signal_points') }}
    where window_months = {{ main_window }}
),

pts_wide as (
    select
        loan_id,
        sum(points)                                     as risk_score,
        {% for i in range(1, 13) -%}
        {%- set code = 'S%02d' % i -%}
        sum(points) filter (where signal_code = '{{ code }}') as pts_{{ code | lower }},
        {% endfor -%}
        string_agg(
            signal_code || ' +' || points,
            ', ' order by points desc, signal_code
        ) filter (where points > 0)                     as score_reasons
    from p
    group by loan_id
),

ranked_reasons as (
    select
        loan_id,
        signal_code || ' ' || matched_rule || ' (+' || points || ')' as reason,
        row_number() over (partition by loan_id order by points desc, signal_code) as rn
    from p
    where points > 0
),

top_reasons as (
    select
        loan_id,
        max(reason) filter (where rn = 1) as reason_1,
        max(reason) filter (where rn = 2) as reason_2,
        max(reason) filter (where rn = 3) as reason_3
    from ranked_reasons
    group by loan_id
),

bands as (
    select * from {{ ref('risk_grade_bands') }}
)

select
    v.*,
    {% for i in range(1, 13) -%}
    {%- set code = 's%02d' % i -%}
    w.pts_{{ code }},
    {% endfor -%}
    w.risk_score,
    b.risk_grade,
    b.grade_label,
    w.score_reasons,
    r.reason_1,
    r.reason_2,
    r.reason_3
from v
join pts_wide w on w.loan_id = v.loan_id
left join top_reasons r on r.loan_id = v.loan_id
left join bands b
  on w.risk_score between b.min_score and b.max_score
