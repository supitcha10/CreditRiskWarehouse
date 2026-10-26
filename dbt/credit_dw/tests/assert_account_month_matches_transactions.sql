{{ config(tags=['role3']) }}
-- Independently aggregate the transaction fact; check flow/counts and recorded
-- min/last balance. Empty-month balances are covered by the continuity test.
with expected as (
    select t.account_id, t.trans_month,
        sum(greatest(t.signed_amount, 0)) as inflow,
        sum(greatest(-t.signed_amount, 0)) as outflow,
        sum(t.signed_amount) as net_flow,
        coalesce(sum(t.amount) filter (where d.is_income), 0) as income,
        coalesce(sum(t.amount) filter (where d.is_cash_withdrawal), 0) as cash_withdrawal,
        coalesce(sum(t.amount) filter (where d.is_penalty), 0) as sanction_interest_amount,
        coalesce(sum(t.amount) filter (where d.is_loan_payment), 0) as loan_payment_amount,
        count(*) as n_trans,
        count(*) filter (where t.balance_after < 0) as n_negative_balance,
        count(*) filter (where d.is_penalty) as n_sanction_interest,
        min(t.balance_after) as min_balance,
        (array_agg(t.balance_after order by t.trans_date desc, t.trans_id desc))[1] as closing_balance
    from {{ ref('fct_transaction') }} t
    left join {{ ref('dim_trans_type') }} d using (trans_type_sk)
    where t.trans_date < date '{{ var("run_month") }}' + interval '1 month'
    group by t.account_id, t.trans_month
), actual as (
    select * from {{ ref('fct_account_month') }}
)
select coalesce(e.account_id, a.account_id) as account_id,
       coalesce(e.trans_month, a.trans_month) as trans_month
from expected e
full outer join actual a using (account_id, trans_month)
where a.account_id is null
   or row(a.inflow, a.outflow, a.net_flow, a.income, a.cash_withdrawal,
          a.sanction_interest_amount, a.loan_payment_amount,
          a.n_trans, a.n_negative_balance, a.n_sanction_interest)
      is distinct from
      row(coalesce(e.inflow, 0), coalesce(e.outflow, 0), coalesce(e.net_flow, 0),
          coalesce(e.income, 0), coalesce(e.cash_withdrawal, 0),
          coalesce(e.sanction_interest_amount, 0), coalesce(e.loan_payment_amount, 0),
          coalesce(e.n_trans, 0), coalesce(e.n_negative_balance, 0), coalesce(e.n_sanction_interest, 0))
   or (e.account_id is not null and
       row(a.min_balance, a.closing_balance) is distinct from row(e.min_balance, e.closing_balance))
