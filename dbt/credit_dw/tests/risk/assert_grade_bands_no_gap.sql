-- [คนที่ 4] ช่วงคะแนนใน risk_grade_bands.csv ต้องต่อกันพอดี ไม่มีช่องว่าง ไม่ซ้อนกัน
with b as (
    select
        risk_grade,
        min_score,
        max_score,
        lag(max_score) over (order by min_score) as prev_max
    from {{ ref('risk_grade_bands') }}
)
select *
from b
where (prev_max is not null and min_score <> prev_max + 1)
   or min_score > max_score
