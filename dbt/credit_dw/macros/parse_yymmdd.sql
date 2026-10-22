{#
  แปลงวันที่แบบ Berka (YYMMDD) เป็น date
  - '930705'           → 1993-07-05
  - '931107 00:00:00'  → 1993-11-07   (card.issued มีเวลาติดมา → ตัดเหลือ 6 ตัวแรก)
  ข้อมูลทั้งชุดอยู่ในช่วง 1993–1998 จึงเติม '19' หน้าเสมอ
#}
{% macro parse_yymmdd(col) -%}
    case
        when nullif(trim({{ col }}), '') is null then null
        else to_date('19' || left(trim({{ col }}), 6), 'YYYYMMDD')
    end
{%- endmacro %}
