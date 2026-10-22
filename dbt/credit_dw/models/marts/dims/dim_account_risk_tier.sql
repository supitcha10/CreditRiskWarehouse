/*
  ประวัติ risk tier แบบ SCD2 ที่อ่านง่าย — แปลงจาก snapshot ให้ช่วงเวลาเป็น "เดือนของข้อมูล"
  (dbt_valid_from ใน snapshot = เวลาที่รัน dbt จริง ซึ่งไม่ใช่เวลาในโลกของข้อมูล 1993–1998)
  ใช้ใน Time Machine dashboard และ KPI R010: บัญชีที่เป็น Red ณ เดือน X
      where X between valid_from and valid_to and risk_tier = 'Red'
*/
with versions as (
    select
        account_id,
        risk_tier,
        tier_reason,
        as_of_month                                                         as valid_from,
        lead(as_of_month) over (partition by account_id order by as_of_month) as next_from
    from {{ ref('snap_account_risk_tier') }}
)
select
    {{ surrogate_key(['account_id', 'valid_from']) }}                    as account_risk_tier_sk,
    {{ surrogate_key(['account_id']) }}                                  as account_sk,
    account_id,
    risk_tier,
    tier_reason,
    valid_from,
    coalesce((next_from - interval '1 day')::date, date '9999-12-31')    as valid_to,
    next_from is null                                                    as is_current
from versions
