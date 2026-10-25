{#-
  [คนที่ 4] INPUT: รายการเงินเข้าออก 1 แถว = 1 transaction (จาก stg_trans ของคนที่ 2)
  ใช้รหัสภาษาเช็ก (*_code) เพราะกฎ signal อ้างรหัส เช่น 'SANKC. UROK', 'VYBER'
  TODO: เมื่อ fct_transaction (คนที่ 3) พร้อม ให้เปลี่ยน ref มาที่ตารางนั้น
-#}
select
    trans_id,
    account_id,
    trans_date      as txn_date,
    type_code       as txn_type,
    operation_code  as operation,
    k_symbol_code   as k_symbol,
    amount,
    signed_amount,
    balance_after   as balance
from {{ ref('stg_trans') }}
