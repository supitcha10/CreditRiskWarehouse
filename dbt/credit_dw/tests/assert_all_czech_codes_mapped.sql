{{ config(tags=['role3']) }}
with codes as (
    select 'type' as column_name, type_code as code from {{ ref('stg_trans') }}
    union select 'operation',operation_code from {{ ref('stg_trans') }}
    union select 'k_symbol',k_symbol_code from {{ ref('stg_trans') }}
    union select 'k_symbol',k_symbol_code from {{ ref('stg_order') }}
    union select 'frequency',frequency_code from {{ ref('stg_account') }}
)
select c.* from codes c left join {{ ref('czech_code_map') }} m using(column_name, code)
where c.code is not null and (m.code is null or m.label_en is null)
