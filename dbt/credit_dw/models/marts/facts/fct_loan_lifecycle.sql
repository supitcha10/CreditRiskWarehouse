{% set month = var('run_month') | string %}
{% if not modules.re.match('^[0-9]{4}-[0-9]{2}-01$', month) %}
    {{ exceptions.raise_compiler_error('run_month must be YYYY-MM-01') }}
{% endif %}
{% set valid_month = modules.datetime.datetime.strptime(month, '%Y-%m-%d') %}
{{ config(materialized='table', schema='core', tags=['facts', 'role3']) }}
with loans as (
    select * from {{ ref('stg_loan') }}
    where loan_date < date '{{ month }}' + interval '1 month'
), paid as (
    select l.loan_id,
        min(t.trans_date) as first_payment_date,
        max(t.trans_date) as last_payment_date,
        count(*) as n_payment_transactions,
        count(distinct t.trans_month) as n_payment_months,
        sum(-t.signed_amount) as payment_amount_total
    from loans l
    join {{ ref('fct_transaction') }} t
      on t.account_id = l.account_id and t.trans_date >= l.loan_date
     and t.trans_date < date '{{ month }}' + interval '1 month'
    join {{ ref('dim_trans_type') }} d on d.trans_type_sk = t.trans_type_sk
    where d.is_loan_payment and t.signed_amount < 0
    group by l.loan_id
), due as (
    -- First scheduled installment is one calendar month after approval.
    select l.loan_id, count(*) as payments_expected
    from loans l
    cross join lateral generate_series(1, l.duration_months) n
    where l.loan_date + n * interval '1 month' < date '{{ month }}' + interval '1 month'
    group by l.loan_id
)
select
    {{ surrogate_key(['l.loan_id']) }} as loan_sk,
    l.loan_id, l.account_id, a.account_sk,
    d.district_sk, d.district_id, d.region_sk, d.region_name,
    b.client_sk as owner_client_sk,
    coalesce(c.card_sk, {{ surrogate_key(['-1']) }}) as owner_card_sk,
    coalesce(c.card_type, 'none') as card_type,
    a.open_date as account_open_date, l.loan_date,
    p.first_payment_date, p.last_payment_date,
    (l.loan_date + l.duration_months * interval '1 month')::date as maturity_date,
    a.open_date_sk as account_open_date_sk,
    to_char(l.loan_date, 'YYYYMMDD')::int as loan_date_sk,
    to_char(p.first_payment_date, 'YYYYMMDD')::int as first_payment_date_sk,
    to_char(p.last_payment_date, 'YYYYMMDD')::int as last_payment_date_sk,
    to_char(l.loan_date + l.duration_months * interval '1 month', 'YYYYMMDD')::int as maturity_date_sk,
    l.amount, l.duration_months, l.monthly_payment,
    coalesce(due.payments_expected, 0)::int as payments_expected,
    least(l.duration_months, floor(coalesce(p.payment_amount_total, 0) / nullif(l.monthly_payment, 0)))::int as payments_made,
    coalesce(p.n_payment_transactions, 0) as n_payment_transactions,
    coalesce(p.n_payment_months, 0) as n_payment_months,
    coalesce(p.payment_amount_total, 0) as payment_amount_total,
    l.status, l.is_bad, l.is_running,
    date '{{ month }}' as as_of_month,
    'dataset_final'::text as status_basis,
    'amount_equivalent_assumed_monthly_schedule'::text as payment_basis
from loans l
left join {{ ref('dim_account') }} a using (account_id)
left join {{ ref('dim_district') }} d
  on d.district_id = a.district_id and l.loan_date between d.valid_from and d.valid_to
left join {{ ref('bridge_account_client') }} b on b.account_sk = a.account_sk and b.is_owner
left join {{ ref('dim_card') }} c
  on c.account_sk = a.account_sk and c.client_sk = b.client_sk and c.issued_date < l.loan_date
left join paid p using (loan_id)
left join due using (loan_id)
