{# One row per trans_id. run_month must be the first day of a data month. #}
{% set month = var('run_month') | string %}
{% if not modules.re.match('^[0-9]{4}-[0-9]{2}-01$', month) %}
    {{ exceptions.raise_compiler_error('run_month must be YYYY-MM-01, for example 1996-06-01') }}
{% endif %}
{% set validated_month = modules.datetime.datetime.strptime(month, '%Y-%m-%d') %}

{# Render at execution time: the table may not exist on the first run.
   The hook runs inside the model transaction. Replacing the entire month also
   removes transactions deleted from the source, including an empty month.
   delete+insert additionally replaces a trans_id moved from another month.
#}
{% set replace_month %}
    {% raw %}
    {% if is_incremental() %}
    delete from {{ this }}
    where batch_month = date '{{ var("run_month") }}'
    {% endif %}
    {% endraw %}
{% endset %}

{{ config(
    materialized='incremental',
    schema='core',
    unique_key='trans_id',
    incremental_strategy='delete+insert',
    on_schema_change='fail',
    pre_hook=replace_month,
    tags=['facts', 'transaction', 'role3'],
    indexes=[
        {'columns': ['trans_id'], 'unique': true},
        {'columns': ['account_id', 'trans_date']},
        {'columns': ['batch_month']}
    ]
) }}

-- Build dimensions first when selecting +fct_transaction. Keys use the same
-- macro as the dimensions; relationship tests detect missing dimension rows.
-- depends_on: {{ ref('dim_account') }}
-- depends_on: {{ ref('dim_date') }}
-- depends_on: {{ ref('dim_trans_type') }}

select
    t.trans_id,
    {{ surrogate_key(['t.account_id']) }} as account_sk,
    to_char(t.trans_date, 'YYYYMMDD')::int as date_sk,
    {{ surrogate_key(['t.type_code', 't.operation_code', 't.k_symbol_code']) }} as trans_type_sk,
    -- Retain natural keys and Czech codes for the risk input contract.
    t.account_id,
    t.trans_date,
    t.trans_month,
    t.type_code,
    t.operation_code,
    t.k_symbol_code,
    t.amount,
    t.signed_amount,
    t.balance_after,
    t.partner_bank,
    t.partner_account,
    t.trans_month as batch_month
from {{ ref('stg_trans') }} t
where t.trans_date < date '{{ month }}' + interval '1 month'
{% if is_incremental() %}
  and t.trans_date >= date '{{ month }}'
{% endif %}
