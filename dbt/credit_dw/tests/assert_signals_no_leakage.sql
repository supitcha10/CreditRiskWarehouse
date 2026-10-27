{{ config(tags=['role3']) }}
select loan_id, window_months, trans_id
from {{ ref('int_loan_txn_window') }}
where txn_date>=loan_date or txn_date<(loan_date-make_interval(months=>window_months))::date
