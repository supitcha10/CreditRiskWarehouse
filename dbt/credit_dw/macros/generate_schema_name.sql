{# ใช้ชื่อ schema ตรง ๆ (staging / core / mart) ไม่เติม prefix ของ target #}
{% macro generate_schema_name(custom_schema_name, node) -%}
    {%- if custom_schema_name is none -%}
        {{ target.schema | trim }}
    {%- else -%}
        {{ custom_schema_name | trim }}
    {%- endif -%}
{%- endmacro %}
