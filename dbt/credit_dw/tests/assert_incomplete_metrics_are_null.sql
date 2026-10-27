{{ config(tags=['role3']) }}
-- Population KPIs must not present partial populations as complete results.
select metric_key, window_months, cohort
from {{ ref('mart_metrics') }}
where metric_key in ('R004', 'R010')
  and data_status <> 'ok'
  and metric_value is not null
