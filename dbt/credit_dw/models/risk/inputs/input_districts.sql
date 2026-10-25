{#-
  [คนที่ 4] INPUT: เขต 1 แถว = 1 เขต × 1 เวอร์ชัน (dim_district SCD2 ของคนที่ 2: สถิติปี 95 / 96)
  ใช้ join แบบ point-in-time: loan_date between valid_from and valid_to
-#}
select
    district_id,
    district_name,
    region_name  as region,
    stat_year,
    unemployment_rate,
    avg_salary,
    valid_from,
    valid_to
from {{ ref('dim_district') }}
