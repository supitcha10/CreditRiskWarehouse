{{ config(tags=['role3']) }}
{{ config(severity='warn') }}
-- Berka's date/trans_id ordering is deterministic, but does not establish
-- intraday economic ordering. Preserve recorded balances and expose gaps.
-- Do not make the equation pass by manufacturing a different closing balance.
select account_id, trans_month, opening_balance, closing_balance, net_flow,
       balance_reconciliation_difference
from {{ ref('fct_account_month') }}
where abs(balance_reconciliation_difference) > 0.01
