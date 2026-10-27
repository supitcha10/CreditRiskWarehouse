{{ config(tags=['role3']) }}
select district_id from {{ ref('dim_district') }}
group by district_id having count(*) filter(where is_current) <> 1
