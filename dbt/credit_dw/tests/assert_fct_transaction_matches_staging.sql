{{ config(tags=['role3']) }}
-- Check the complete selected month, including values, missing and extra rows.
-- This also fails if staging no longer retains the month being replayed.
with expected as (
    select * from {{ ref('stg_trans') }}
    where trans_date >= date '{{ var("run_month") }}'
      and trans_date < date '{{ var("run_month") }}' + interval '1 month'
), actual as (
    select * from {{ ref('fct_transaction') }}
    where batch_month = date '{{ var("run_month") }}'
)
select coalesce(e.trans_id, a.trans_id) as trans_id
from expected e
full outer join actual a on a.trans_id = e.trans_id
where e.trans_id is null or a.trans_id is null
   or row(e.account_id, e.trans_date, e.trans_month, e.type_code,
          e.operation_code, e.k_symbol_code, e.amount, e.signed_amount,
          e.balance_after, e.partner_bank, e.partner_account)
      is distinct from
      row(a.account_id, a.trans_date, a.trans_month, a.type_code,
          a.operation_code, a.k_symbol_code, a.amount, a.signed_amount,
          a.balance_after, a.partner_bank, a.partner_account)
