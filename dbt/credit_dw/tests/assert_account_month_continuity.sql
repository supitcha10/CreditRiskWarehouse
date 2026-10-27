{{ config(tags=['role3']) }}
with history as (
    select *, lag(closing_balance) over (
        partition by account_id order by trans_month
    ) as previous_closing
    from {{ ref('fct_account_month') }}
), first_transaction as (
    select distinct on (account_id) account_id, trans_month,
           balance_after - signed_amount as inferred_opening
    from {{ ref('fct_transaction') }}
    where trans_date < date '{{ var("run_month") }}' + interval '1 month'
    order by account_id, trans_date, trans_id
)
select h.account_id, h.trans_month
from history h
left join first_transaction f using (account_id)
where h.opening_balance is distinct from coalesce(h.previous_closing,
          case when h.trans_month = f.trans_month then f.inferred_opening end)
   or (h.n_trans = 0 and
       row(h.closing_balance, h.min_balance) is distinct from row(h.previous_closing, h.previous_closing))
   or (h.trans_month < f.trans_month and
       (h.opening_balance is not null or h.closing_balance is not null or h.min_balance is not null))
   or h.month_end_date is distinct from (h.trans_month + interval '1 month - 1 day')::date
   or h.month_end_date_sk is distinct from to_char(h.month_end_date, 'YYYYMMDD')::int
   or h.has_transactions is distinct from (h.n_trans > 0)
   or h.has_negative_balance is distinct from (h.n_negative_balance > 0)
   or h.has_sanction_interest is distinct from (h.n_sanction_interest > 0)
   or h.has_known_balance is distinct from (h.closing_balance is not null)
   or h.balance_reconciliation_difference is distinct from (h.closing_balance - h.opening_balance - h.net_flow)
