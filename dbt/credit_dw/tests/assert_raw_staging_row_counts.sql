{{ config(tags=['role3']) }}
{% set tables = ['account','client','disp','card','district','loan','order','trans'] %}
{% for name in tables %}
select '{{ name }}'::text as table_name
where (select count(*) from {{ source('raw', name) }})
   <> (select count(*) from {{ ref('stg_' ~ name) }})
{% if not loop.last %}union all{% endif %}
{% endfor %}
