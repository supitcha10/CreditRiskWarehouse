{#
  SCD Type 2 ของ risk tier รายบัญชี — 1 เวอร์ชันใหม่ทุกครั้งที่ tier เปลี่ยน
  Time Machine DAG เรียกทีละเดือน (ต้องเรียงเดือน ห้ามรันขนานกัน):
      dbt snapshot --select snap_account_risk_tier --vars "{'run_month': '1993-01-01'}"
  as_of_month ในแต่ละเวอร์ชัน = เดือนแรกที่ tier นั้นเริ่ม ("บัญชีนี้เริ่มแดงตั้งแต่เดือนไหน")
#}
{% snapshot snap_account_risk_tier %}
{{
  config(
    target_schema='core',
    unique_key='account_id',
    strategy='check',
    check_cols=['risk_tier'],
  )
}}
select * from {{ ref('int_account_risk_tier') }}
{% endsnapshot %}
