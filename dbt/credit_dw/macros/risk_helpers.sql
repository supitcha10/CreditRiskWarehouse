{#- [คนที่ 4] macro ช่วยแปลงค่าจาก raw ที่อาจโหลดมาเป็น text หรือเป็น type จริงก็ได้ -#}

{#- แปลงเป็นตัวเลข: ค่าว่าง / '?' / ข้อความ → null -#}
{% macro clean_num(col) -%}
    case
        when trim({{ col }}::text) ~ '^-?[0-9]+(\.[0-9]+)?$'
        then trim({{ col }}::text)::numeric
    end
{%- endmacro %}

{#- แปลงวันที่แบบเช็ก (YYMMDD เช่น 930705 หรือ '931107 00:00:00') หรือ date ปกติ -#}
{% macro parse_cz_date(col) -%}
    case
        when trim({{ col }}::text) ~ '^[0-9]{6}'
        then to_date(left(trim({{ col }}::text), 6), 'YYMMDD')
        else nullif(trim({{ col }}::text), '')::date
    end
{%- endmacro %}

{#- ข้อความ: ตัดช่องว่าง, ค่าว่าง → null -#}
{% macro clean_text(col) -%}
    nullif(trim({{ col }}::text), '')
{%- endmacro %}

{#- เทียบค่ากับกฎใน scorecard_weights.csv -#}
{% macro rule_match(value_col, op_col, threshold_col) -%}
    case {{ op_col }}
        when '>'  then {{ value_col }} >  {{ threshold_col }}
        when '>=' then {{ value_col }} >= {{ threshold_col }}
        when '<'  then {{ value_col }} <  {{ threshold_col }}
        when '<=' then {{ value_col }} <= {{ threshold_col }}
        when '='  then {{ value_col }} =  {{ threshold_col }}
        else false
    end
{%- endmacro %}
