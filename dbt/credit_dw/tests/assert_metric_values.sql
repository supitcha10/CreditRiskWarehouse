{{ config(tags=['role3']) }}
select metric_key,window_months,cohort from {{ ref('mart_metrics') }}
where data_status='ok' and (
    metric_value is null or (metric_value<0 and metric_key<>'R009')
    or (metric_key in ('R001','R002','R005','R006') and metric_value>100)
)
union all
select metric_key,0,'missing_catalog_key' from {{ ref('metric_definition') }}
where metric_key not in (select metric_key from {{ ref('mart_metrics') }})
