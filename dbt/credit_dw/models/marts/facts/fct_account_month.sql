{# Periodic snapshot: one account x calendar month through run_month.
   Rebuild the table so historical corrections propagate through empty months.
#}
{% set month = var('run_month') | string %}
{% if not modules.re.match('^[0-9]{4}-[0-9]{2}-01$', month) %}
    {{ exceptions.raise_compiler_error('run_month must be YYYY-MM-01') }}
{% endif %}
{% set validated_month = modules.datetime.datetime.strptime(month, '%Y-%m-%d') %}

{{ config(
    materialized='table', schema='core', tags=['facts', 'account_month', 'role3'],
    indexes=[
        {'columns': ['account_sk', 'month_end_date_sk'], 'unique': true},
        {'columns': ['trans_month']}
    ]
) }}
-- depends_on: {{ ref('dim_date') }}

with transactions as (
    select
        t.*,
        d.is_income,
        d.is_cash_withdrawal,
        d.is_penalty,
        d.is_loan_payment,
        row_number() over (
            partition by t.account_id, t.trans_month
            order by t.trans_date, t.trans_id
        ) as first_in_month,
        row_number() over (
            partition by t.account_id, t.trans_month
            order by t.trans_date desc, t.trans_id desc
        ) as last_in_month
    from {{ ref('fct_transaction') }} t
    left join {{ ref('dim_trans_type') }} d using (trans_type_sk)
    where t.trans_date < date '{{ month }}' + interval '1 month'
), monthly as (
    select
        account_id, trans_month,
        max(balance_after - signed_amount) filter (where first_in_month = 1) as first_observed_opening,
        max(balance_after) filter (where last_in_month = 1) as observed_closing,
        min(balance_after) as observed_min,
        sum(amount) filter (where signed_amount > 0) as inflow,
        sum(amount) filter (where signed_amount < 0) as outflow,
        sum(signed_amount) as net_flow,
        sum(amount) filter (where is_income) as income,
        sum(amount) filter (where is_cash_withdrawal) as cash_withdrawal,
        sum(amount) filter (where is_penalty) as sanction_interest_amount,
        sum(amount) filter (where is_loan_payment) as loan_payment_amount,
        count(*) as n_trans,
        count(*) filter (where balance_after < 0) as n_negative_balance,
        count(*) filter (where is_penalty) as n_sanction_interest
    from transactions
    group by account_id, trans_month
), calendar as (
    select a.account_sk, a.account_id, a.open_date, m::date as trans_month
    from {{ ref('dim_account') }} a
    cross join lateral generate_series(
        date_trunc('month', a.open_date), date '{{ month }}', interval '1 month'
    ) m
), grouped as (
    select
        c.*, m.first_observed_opening, m.observed_closing, m.observed_min,
        coalesce(m.inflow, 0) as inflow,
        coalesce(m.outflow, 0) as outflow,
        coalesce(m.net_flow, 0) as net_flow,
        coalesce(m.income, 0) as income,
        coalesce(m.cash_withdrawal, 0) as cash_withdrawal,
        coalesce(m.sanction_interest_amount, 0) as sanction_interest_amount,
        coalesce(m.loan_payment_amount, 0) as loan_payment_amount,
        coalesce(m.n_trans, 0) as n_trans,
        coalesce(m.n_negative_balance, 0) as n_negative_balance,
        coalesce(m.n_sanction_interest, 0) as n_sanction_interest,
        count(m.observed_closing) over (
            partition by c.account_id order by c.trans_month
            rows between unbounded preceding and current row
        ) as balance_group
    from calendar c
    left join monthly m using (account_id, trans_month)
), carried as (
    select *, max(observed_closing) over (
        partition by account_id, balance_group
    ) as closing_balance
    from grouped
), balances as (
    select *, coalesce(
        lag(closing_balance) over (partition by account_id order by trans_month),
        first_observed_opening
    ) as opening_balance
    from carried
)
select
    account_sk, account_id, trans_month,
    (trans_month + interval '1 month - 1 day')::date as month_end_date,
    to_char(trans_month + interval '1 month - 1 day', 'YYYYMMDD')::int as month_end_date_sk,
    opening_balance, closing_balance,
    coalesce(observed_min, closing_balance) as min_balance,
    inflow, outflow, net_flow, income, cash_withdrawal,
    sanction_interest_amount, loan_payment_amount,
    n_trans, n_negative_balance, n_sanction_interest,
    n_trans > 0 as has_transactions,
    n_negative_balance > 0 as has_negative_balance,
    n_sanction_interest > 0 as has_sanction_interest,
    closing_balance is not null as has_known_balance,
    closing_balance - opening_balance - net_flow as balance_reconciliation_difference
from balances
