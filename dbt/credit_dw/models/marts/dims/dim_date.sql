-- 1 แถว = 1 วัน ครอบคลุมข้อมูลทั้งหมด (1993-01-01 → 1998-12-31) · role-playing: trans / loan / open / issued
with days as (
    select d::date as full_date
    from generate_series(date '1993-01-01', date '1998-12-31', interval '1 day') d
)
select
    to_char(full_date, 'YYYYMMDD')::int                    as date_sk,
    full_date,
    extract(year    from full_date)::smallint              as year,
    extract(quarter from full_date)::smallint              as quarter,
    extract(month   from full_date)::smallint              as month,
    to_char(full_date, 'YYYY-MM')                          as year_month,
    date_trunc('month', full_date)::date                   as month_start,
    trim(to_char(full_date, 'Month'))                      as month_name,
    extract(isodow  from full_date)::smallint              as day_of_week,     -- 1 = จันทร์
    extract(isodow  from full_date) in (6, 7)              as is_weekend,
    full_date = (date_trunc('month', full_date) + interval '1 month - 1 day')::date as is_month_end
from days
