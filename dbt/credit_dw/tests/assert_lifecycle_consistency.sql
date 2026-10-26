{{ config(tags=['role3']) }}
select f.loan_id from {{ ref('fct_loan_lifecycle') }} f
left join {{ ref('dim_district') }} d using(district_sk)
where f.loan_date < f.account_open_date
   or f.first_payment_date<f.loan_date or f.last_payment_date<f.first_payment_date
   or f.last_payment_date>=date '{{ var("run_month") }}'+interval '1 month'
   or f.loan_date>=date '{{ var("run_month") }}'+interval '1 month'
   or f.loan_date not between d.valid_from and d.valid_to
   or f.payments_made<0 or f.payments_made>f.duration_months
   or f.payments_expected<0 or f.payments_expected>f.duration_months
   or f.monthly_payment<=0 or f.duration_months<=0
   or f.payments_made is distinct from least(f.duration_months,floor(f.payment_amount_total/nullif(f.monthly_payment,0)))::int
   or f.is_bad is distinct from (f.status in ('B','D'))
   or f.is_running is distinct from (f.status in ('C','D'))
   or f.status not in ('A','B','C','D')
union all
select loan_id from {{ ref('stg_loan') }}
where loan_date<date '{{ var("run_month") }}'+interval '1 month'
  and loan_id not in (select loan_id from {{ ref('fct_loan_lifecycle') }})
