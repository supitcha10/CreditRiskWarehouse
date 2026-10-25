{#- [คนที่ 4] เทียบค่ากับกฎใน scorecard_weights.csv -#}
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
