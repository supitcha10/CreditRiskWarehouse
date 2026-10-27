{{ config(tags=['role3']) }}
with districts as (
    select region_name,sum(n_loans) as n_loans,sum(n_bad) as n_bad,
           sum(total_amount) as total_amount,sum(inhabitants) as inhabitants
    from {{ ref('agg_district_loan_rollup') }} where grain='district' group by region_name
), regions as (select * from {{ ref('agg_district_loan_rollup') }} where grain='region')
select coalesce(d.region_name,r.region_name) as region_name
from districts d full join regions r using(region_name)
where row(d.n_loans,d.n_bad,d.total_amount,d.inhabitants)
      is distinct from row(r.n_loans,r.n_bad,r.total_amount,r.inhabitants)
