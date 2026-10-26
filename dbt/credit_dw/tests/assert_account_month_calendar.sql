{{ config(tags=['role3']) }}
-- Calendar completeness and exact bounds, independent of observed activity.
with expected as (
    select a.account_sk, a.account_id, m::date as trans_month
    from {{ ref('dim_account') }} a
    cross join lateral generate_series(
        date_trunc('month', a.open_date), date '{{ var("run_month") }}', interval '1 month'
    ) m
), actual as (
    select account_sk, account_id, trans_month from {{ ref('fct_account_month') }}
)
select * from (
    (select * from expected except all select * from actual)
    union all
    (select * from actual except all select * from expected)
) differences
