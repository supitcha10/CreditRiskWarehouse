{#
  SCD Type 2 ของ risk tier รายบัญชี — 1 เวอร์ชันใหม่ทุกครั้งที่ tier เปลี่ยน
  Time Machine DAG เรียกทีละเดือน (ต้องเรียงเดือน ห้ามรันขนานกัน):
      dbt build --select int_account_risk_tier snap_account_risk_tier --vars "{'run_month': '1993-01-01'}"
  ⚠️ ต้อง build int_account_risk_tier (view) พร้อมกันทุกครั้ง — ถ้าสั่ง `dbt snapshot` อย่างเดียว
     view จะยังเป็นของ run_month เก่า และ snapshot จะไม่เห็นการเปลี่ยน tier เลย
  เสร็จทุกเดือนแล้วค่อย `dbt run --select dim_account_risk_tier`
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
