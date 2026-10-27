{{ config(tags=['role3']) }}
select m.metric_key,m.cohort from {{ ref('mart_metrics') }} m
join {{ ref('mart_backtest_summary') }} b on b.backtest_period=m.cohort
where m.window_months={{ var('signal_window_months',6) }}
  and m.data_status='ok'
  -- Role 4's summary has no cutoff. Compare only matching populations;
  -- warn_external_analytics_cutoff separately exposes future source loans.
  and m.n_observations=b.n_loans
  and ((m.metric_key='R006' and round(m.metric_value,1) is distinct from b.capture_top20_pct)
    or (m.metric_key='R007' and round(m.metric_value,2) is distinct from b.lift_top20))
