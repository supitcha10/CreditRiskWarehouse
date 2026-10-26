{{ config(tags=['role3']) }}
select cube_sk as row_key from {{ ref('agg_bad_rate_cube') }}
where n_bad<0 or n_bad>n_loans
   or bad_rate_pct is distinct from 100.0*n_bad/nullif(n_loans,0)
   or total_amount<bad_amount or bad_amount<0
union all
select rollup_sk from {{ ref('agg_district_loan_rollup') }}
where n_bad<0 or n_bad>n_loans
   or bad_rate_pct is distinct from 100.0*n_bad/nullif(n_loans,0)
   or total_amount<bad_amount or bad_amount<0
