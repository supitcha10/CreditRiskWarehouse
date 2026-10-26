{{ config(tags=['role3']) }}
with expected as (select order_id,account_id,amount,bank_to,account_to,k_symbol_code from {{ ref('stg_order') }}),
actual as (select order_id,account_id,amount,bank_to,account_to,k_symbol_code from {{ ref('fct_standing_order') }})
select * from ((select * from expected except all select * from actual)
union all (select * from actual except all select * from expected)) differences
