{#
  birth_number ของ Berka = YYMMDD สำหรับผู้ชาย และ YY(MM+50)DD สำหรับผู้หญิง
  เช่น '706213' → ผู้หญิง เกิด 1970-12-13
#}
{% macro birth_gender(col) -%}
    case when substr(trim({{ col }}), 3, 2)::int > 50 then 'F' else 'M' end
{%- endmacro %}

{% macro birth_date(col) -%}
    make_date(
        1900 + substr(trim({{ col }}), 1, 2)::int,
        substr(trim({{ col }}), 3, 2)::int - case when substr(trim({{ col }}), 3, 2)::int > 50 then 50 else 0 end,
        substr(trim({{ col }}), 5, 2)::int
    )
{%- endmacro %}
