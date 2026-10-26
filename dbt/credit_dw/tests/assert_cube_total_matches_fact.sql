{{ config(tags=['role3']) }}
with expected as (
    select count(*) as n_loans,count(*) filter(where is_bad) as n_bad,
        coalesce(sum(amount),0) as total_amount,coalesce(sum(amount) filter(where is_bad),0) as bad_amount
    from {{ ref('fct_loan_lifecycle') }}
), masks as (
    select generate_series(0,7) as grouping_mask from expected where n_loans>0
    union all select 7 from expected where n_loans=0
), actual as (
    select grouping_mask,sum(n_loans) as n_loans,sum(n_bad) as n_bad,
           sum(total_amount) as total_amount,sum(bad_amount) as bad_amount
    from {{ ref('agg_bad_rate_cube') }} group by grouping_mask
)
select m.grouping_mask from masks m cross join expected e left join actual a using(grouping_mask)
where row(a.n_loans,a.n_bad,a.total_amount,a.bad_amount)
      is distinct from row(e.n_loans,e.n_bad,e.total_amount,e.bad_amount)
