{{ config(tags=['role3']) }}
-- Local measure, month and key invariants. Source codes are checked in YAML.
select trans_id
from {{ ref('fct_transaction') }} t
where amount < 0
   or signed_amount is distinct from
      case when type_code = 'PRIJEM' then amount else -amount end
   or trans_month is distinct from date_trunc('month', trans_date)::date
   or batch_month is distinct from trans_month
   or account_sk is distinct from {{ surrogate_key(['t.account_id']) }}
   or date_sk is distinct from to_char(trans_date, 'YYYYMMDD')::int
   or trans_type_sk is distinct from
      {{ surrogate_key(['t.type_code', 't.operation_code', 't.k_symbol_code']) }}
