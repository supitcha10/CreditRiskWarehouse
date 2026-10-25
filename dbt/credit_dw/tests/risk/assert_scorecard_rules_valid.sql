-- [คนที่ 4] กฎใน scorecard_weights.csv ต้องถูกต้อง: operator ที่รองรับ, แต้มไม่ติดลบ, rule_order ไม่ซ้ำ
select signal_code, rule_order, operator, points, 'bad operator or points' as problem
from {{ ref('scorecard_weights') }}
where operator not in ('>', '>=', '<', '<=', '=')
   or points < 0
   or threshold is null

union all

select signal_code, rule_order, null, null, 'duplicate rule_order'
from {{ ref('scorecard_weights') }}
group by signal_code, rule_order
having count(*) > 1
