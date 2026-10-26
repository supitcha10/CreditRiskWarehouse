{{ config(tags=['role3']) }}
-- Population KPIs must not present partial populations as complete results.
select metric_key, window_months, cohort
from {{ ref('mart_metrics') }}
where metric_key in ('R004', 'R010')
  and data_status <> 'ok'
  and metric_value is not null
union all
-- Independently require a partial result when source features flag thin files.
select m.metric_key, m.window_months, m.cohort
from {{ ref('mart_metrics') }} m
where m.metric_key='R004'
  and (m.data_status='ok' or m.metric_value is not null)
  and exists (
    select 1 from {{ ref('fct_loan_signals') }} s
    join {{ ref('fct_loan_lifecycle') }} l using(loan_id)
    where s.window_months=m.window_months and s.is_thin_file
      and (m.cohort='all'
           or (m.cohort='train' and extract(year from l.loan_date)<={{ var('train_end_year',1996) }})
           or (m.cohort='test' and extract(year from l.loan_date)>{{ var('train_end_year',1996) }}))
  )
