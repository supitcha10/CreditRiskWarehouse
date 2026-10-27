{{ config(materialized='table', schema='mart', tags=['role3']) }}
{% set windows = var('signal_windows', [3, 6, 12]) %}
with cohorts as (
    select unnest(array['all','train','test']) as cohort
), loan_group as (
    select 'all'::text as cohort, l.* from {{ ref('fct_loan_lifecycle') }} l
    union all
    select case when extract(year from loan_date) <= {{ var('train_end_year', 1996) }}
                then 'train' else 'test' end, l.* from {{ ref('fct_loan_lifecycle') }} l
), loan_stats as (
    select c.cohort, count(l.loan_id) as n_loans,
        count(l.loan_id) filter(where l.is_bad) as n_bad,
        count(l.loan_id) filter(where l.status in ('C','D')) as n_running,
        count(l.loan_id) filter(where l.status='D') as n_d,
        coalesce(sum(l.amount) filter(where l.is_bad),0) as bad_amount
    from cohorts c left join loan_group l using(cohort) group by c.cohort
), feature_rows as (
    select l.cohort, s.*
    from loan_group l join {{ ref('fct_loan_signals') }} s using(loan_id)
    where s.risk_score is not null
), ranked as (
    select *, row_number() over(partition by cohort, window_months order by risk_score desc, loan_id) as score_rank,
        count(*) over(partition by cohort, window_months) as n_period
    from feature_rows
), risk_stats as (
    select cohort, window_months, count(*) as n_scored,
        -- A computable S06 is insufficient when the source flags a thin file.
        sum(s06_payment_burden) filter(where not is_thin_file) as burden_sum,
        count(s06_payment_burden) filter(where not is_thin_file) as n_burden,
        count(*) filter(where is_bad) as n_bad,
        count(*) filter(where score_rank <= n_period * 0.2) as n_top20,
        count(*) filter(where is_bad and score_rank <= n_period * 0.2) as n_bad_top20,
        coalesce(sum(amount) filter(where status in (
          {% for s in var('watchlist_status', ['C']) %}'{{ s }}'{% if not loop.last %},{% endif %}{% endfor %})
          and risk_grade in ({% for g in var('watchlist_grades', ['D','E']) %}'{{ g }}'{% if not loop.last %},{% endif %}{% endfor %})),0) as watch_amount
    from ranked group by cohort, window_months
), risk_groups as (
    select l.*, w.window_months, r.n_scored, r.burden_sum, r.n_burden,
        r.n_top20, r.n_bad_top20, r.watch_amount
    from loan_stats l cross join (select unnest(array[{{ windows | join(',') }}]) as window_months) w
    left join risk_stats r using(cohort, window_months)
), monthly_totals as (
    select trans_month, sum(closing_balance) as total_balance,
        count(*) filter(where not has_known_balance) as n_unknown
    from {{ ref('fct_account_month') }}
    where trans_month <= date '{{ var("run_month") }}'
    group by trans_month
), account_stats as (
    select count(*) as n_accounts, count(*) filter(where has_negative_balance) as n_negative
    from {{ ref('fct_account_month') }} where trans_month = date '{{ var("run_month") }}'
), tier_stats as (
    select count(*) as n_observed, count(*) filter(where risk_tier='Red') as n_red
    from {{ ref('dim_account_risk_tier') }}
    where date '{{ var("run_month") }}' between valid_from and valid_to
), metric_values as (
    select 'R001'::text as metric_key, 0 as window_months, cohort,
        n_bad::numeric as numerator, n_loans::numeric as denominator,
        100.0*n_bad/nullif(n_loans,0) as metric_value, n_loans as n_observations,
        case when n_loans=0 then 'undefined_denominator' else 'ok' end as data_status
    from loan_stats
    union all
    select 'R002',0,cohort,n_d,n_running,100.0*n_d/nullif(n_running,0),n_running,
        case when n_running=0 then 'undefined_denominator' else 'ok' end from loan_stats
    union all
    select 'R003',0,cohort,bad_amount,null,bad_amount,n_loans,'ok' from loan_stats
    union all
    -- R004 นิยาม = เฉลี่ย S06 ของสินเชื่อที่ไม่ใช่ thin file (thin file มีประวัติไม่พอ จึงไม่นับ)
    -- n_observations = จำนวนสินเชื่อที่ใช้คำนวณจริง ให้ dashboard แสดงคู่กัน
    select 'R004',window_months,cohort,burden_sum,n_burden,
        case when n_scored=n_loans then burden_sum/nullif(n_burden,0) end,
        coalesce(n_burden,0),
        case when coalesce(n_scored,0)<n_loans then 'missing_input'
             when coalesce(n_burden,0)=0 then 'undefined_denominator' else 'ok' end from risk_groups
    union all
    select 'R005',0,'all',n_negative,n_accounts,100.0*n_negative/nullif(n_accounts,0),n_accounts,
        case when n_accounts=0 then 'undefined_denominator' else 'ok' end from account_stats
    union all
    select 'R006',window_months,cohort,n_bad_top20,n_bad,
        case when n_scored=n_loans then 100.0*n_bad_top20/nullif(n_bad,0) end,coalesce(n_scored,0),
        case when coalesce(n_scored,0)<n_loans then 'missing_input'
             when n_bad=0 then 'undefined_denominator' else 'ok' end from risk_groups
    union all
    select 'R007',window_months,cohort,
        n_bad_top20::numeric/nullif(n_top20,0),n_bad::numeric/nullif(n_loans,0),
        case when n_scored=n_loans then (n_bad_top20::numeric/nullif(n_top20,0))/nullif(n_bad::numeric/nullif(n_loans,0),0) end,
        coalesce(n_scored,0),
        case when coalesce(n_scored,0)<n_loans then 'missing_input'
             when n_bad=0 or coalesce(n_top20,0)=0 then 'undefined_denominator' else 'ok' end from risk_groups
    union all
    select 'R008',window_months,cohort,watch_amount,null,
        case when coalesce(n_scored,0)=n_loans then coalesce(watch_amount,0) end,coalesce(n_scored,0),
        case when coalesce(n_scored,0)<n_loans then 'missing_input' else 'ok' end from risk_groups
    union all
    select 'R009',0,'all',sum(total_balance),count(total_balance),avg(total_balance),count(*),
        case when count(total_balance)=0 then 'missing_input'
             when coalesce(sum(n_unknown),0)>0 then 'partial_history' else 'ok' end from monthly_totals
    union all
    select 'R010',0,'all',t.n_red,null,
        case when t.n_observed>0 and t.n_observed=a.n_accounts then t.n_red end,t.n_observed,
        case when t.n_observed=0 then 'missing_input'
             when t.n_observed<>a.n_accounts then 'partial_history' else 'ok' end
    from tier_stats t cross join account_stats a
)
select {{ surrogate_key(['v.metric_key', 'v.window_months', 'v.cohort']) }} as metric_sk,
    date '{{ var("run_month") }}' as as_of_month, v.*,
    d.metric_name, d.unit, d.formula, d.status_basis
from metric_values v join {{ ref('metric_definition') }} d using(metric_key)
