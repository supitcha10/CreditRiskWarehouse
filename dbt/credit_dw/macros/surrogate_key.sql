{#
  Surrogate key = md5 ของ natural key → ได้ค่าเดิมทุกครั้งที่ rebuild / Time Machine รันซ้ำ
  ทุกคนในทีมต้องใช้ macro นี้ตัวเดียวกัน (เช่น fact ใช้ surrogate_key(['account_id']) ให้ตรงกับ dim_account)
  NULL ถูกแทนด้วย '~' เพื่อให้ key ไม่เป็น NULL
#}
{% macro surrogate_key(cols) -%}
    md5(concat_ws('|'
    {%- for c in cols %}, coalesce(cast({{ c }} as text), '~'){% endfor -%}
    ))
{%- endmacro %}
