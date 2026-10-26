{{ config(materialized='table', schema='mart', tags=['role3']) }}
-- Diagnostic, not a revised balance. Keep ambiguity visible for handoff.
select account_id, account_sk, trans_month, opening_balance, closing_balance,
    net_flow, balance_reconciliation_difference,
    case when abs(balance_reconciliation_difference)<=1 then 'gap_up_to_1_czk'
         else 'gap_over_1_czk' end as gap_band,
    'unresolved_source_order_or_precision'::text as investigation_status
from {{ ref('fct_account_month') }}
where abs(balance_reconciliation_difference)>0.01
