-- 1 แถว = 1 ลูกค้า · age_band คิด ณ สิ้นข้อมูล (1998-12-31) — อายุ ณ วันกู้ให้คำนวณใน signals จาก birth_date
select
    {{ surrogate_key(['c.client_id']) }}                       as client_sk,
    c.client_id,
    c.gender,
    c.birth_date,
    extract(year from c.birth_date)::smallint                  as birth_year,
    case
        when date_part('year', age(date '1998-12-31', c.birth_date)) < 25 then '18-24'
        when date_part('year', age(date '1998-12-31', c.birth_date)) < 35 then '25-34'
        when date_part('year', age(date '1998-12-31', c.birth_date)) < 45 then '35-44'
        when date_part('year', age(date '1998-12-31', c.birth_date)) < 55 then '45-54'
        when date_part('year', age(date '1998-12-31', c.birth_date)) < 65 then '55-64'
        else '65+'
    end                                                         as age_band,
    c.district_id                                               as home_district_id
from {{ ref('stg_client') }} c
