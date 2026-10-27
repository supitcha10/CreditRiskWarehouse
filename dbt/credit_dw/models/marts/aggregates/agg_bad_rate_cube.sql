{{ config(materialized='table', schema='mart', tags=['role3']) }}
with cube as (
    select date '{{ var("run_month") }}' as as_of_month, region_name, card_type, duration_months,
        grouping(region_name, card_type, duration_months) as grouping_mask,
        count(*) as n_loans, count(*) filter(where is_bad) as n_bad,
        coalesce(sum(amount), 0) as total_amount,
        coalesce(sum(amount) filter(where is_bad), 0) as bad_amount
    from {{ ref('fct_loan_lifecycle') }}
    group by cube(region_name, card_type, duration_months)
)
select {{ surrogate_key(['as_of_month', 'grouping_mask', 'region_name', 'card_type', 'duration_months']) }} as cube_sk,
       *, 100.0 * n_bad / nullif(n_loans, 0) as bad_rate_pct
from cube
