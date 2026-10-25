{{ config(severity = 'warn') }}
-- [คนที่ 4] (เตือน ไม่ทำให้ build พัง) อัตราหนี้เสียควรไล่ขึ้นจาก A → E ในข้อมูลทั้งหมด
-- ถ้าเตือน: ลองปรับช่วงเกรดใน risk_grade_bands.csv หรือแต้มใน scorecard_weights.csv
with g as (
    select
        risk_grade,
        bad_rate_pct,
        lag(bad_rate_pct) over (order by risk_grade) as prev_bad_rate_pct
    from {{ ref('mart_backtest_grade') }}
    where backtest_period = 'all'
)
select *
from g
where prev_bad_rate_pct is not null
  and bad_rate_pct < prev_bad_rate_pct
