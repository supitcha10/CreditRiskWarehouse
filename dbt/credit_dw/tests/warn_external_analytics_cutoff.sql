{{ config(tags=['role3']) }}
{{ config(severity='warn') }}
-- External analytics still read staging; role 3 cannot change these files.
select loan_id,window_months from {{ ref('fct_loan_signals') }}
where loan_date>=date '{{ var("run_month") }}'+interval '1 month'
