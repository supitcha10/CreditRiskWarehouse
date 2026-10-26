{{ config(tags=['role3']) }}
select a.district_id, a.district_sk, b.district_sk as other_version
from {{ ref('dim_district') }} a join {{ ref('dim_district') }} b
  on a.district_id=b.district_id and a.district_sk < b.district_sk
 and a.valid_from<=b.valid_to and b.valid_from<=a.valid_to
union all
select district_id, district_sk, district_sk from {{ ref('dim_district') }} where valid_from>valid_to
