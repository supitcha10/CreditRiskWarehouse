{{ config(tags=['role3']) }}
with paid as (
    select l.loan_id,sum(-t.signed_amount) as total,
        count(*) as n_payments,min(t.trans_date) as first_date,max(t.trans_date) as last_date
    from {{ ref('stg_loan') }} l
    join {{ ref('fct_transaction') }} t on t.account_id=l.account_id and t.trans_date>=l.loan_date
    join {{ ref('dim_trans_type') }} d using(trans_type_sk)
    where d.is_loan_payment and t.signed_amount<0
      and t.trans_date<date '{{ var("run_month") }}'+interval '1 month'
    group by l.loan_id
)
select f.loan_id from {{ ref('fct_loan_lifecycle') }} f left join paid p using(loan_id)
where row(f.payment_amount_total,f.n_payment_transactions,f.first_payment_date,f.last_payment_date)
      is distinct from row(coalesce(p.total,0),coalesce(p.n_payments,0),p.first_date,p.last_date)
