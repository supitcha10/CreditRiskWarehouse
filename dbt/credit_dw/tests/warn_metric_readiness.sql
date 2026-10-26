{{ config(tags=['role3']) }}
{{ config(severity='warn') }}
select metric_key,window_months,cohort,data_status from {{ ref('mart_metrics') }}
where data_status<>'ok'
