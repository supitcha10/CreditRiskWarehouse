{{ config(tags=['role3']) }}
with expected as (
    select d.metric_key, w.window_months, c.cohort
    from {{ ref('metric_definition') }} d
    cross join (select unnest(array[0,{{ var('signal_windows',[3,6,12]) | join(',') }}]) as window_months) w
    cross join (select unnest(array['all','train','test']) as cohort) c
    where ((d.metric_key in ('R004','R006','R007','R008') and w.window_months<>0)
        or (d.metric_key not in ('R004','R006','R007','R008') and w.window_months=0))
      and (d.metric_key not in ('R005','R009','R010') or c.cohort='all')
), actual as (
    select metric_key,window_months,cohort from {{ ref('mart_metrics') }}
)
select * from ((select * from expected except all select * from actual)
union all (select * from actual except all select * from expected)) differences
