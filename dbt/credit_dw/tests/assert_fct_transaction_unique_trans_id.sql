{{ config(tags=['role3']) }}
-- Explicit grain assertion required by the project plan.
select trans_id, count(*) as n_rows
from {{ ref('fct_transaction') }}
group by trans_id
having count(*) > 1 or trans_id is null
