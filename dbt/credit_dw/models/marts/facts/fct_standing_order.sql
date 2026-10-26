{{ config(materialized='table', schema='core', tags=['facts', 'role3']) }}
-- Orders have no effective dates: this is a source inventory, not history.
-- depends_on: {{ ref('dim_account') }}
-- depends_on: {{ ref('dim_trans_type') }}
select
    o.order_id,
    {{ surrogate_key(['o.account_id']) }} as account_sk,
    {{ surrogate_key(["'VYDAJ'", "'PREVOD NA UCET'", 'o.k_symbol_code']) }} as trans_type_sk,
    o.account_id, o.bank_to, o.account_to, o.k_symbol_code, o.k_symbol,
    o.amount,
    false as has_effective_dates
from {{ ref('stg_order') }} o
