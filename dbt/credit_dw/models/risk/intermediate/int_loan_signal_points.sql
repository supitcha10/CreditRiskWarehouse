{#-
  [คนที่ 4] แปลงค่าสัญญาณเป็นแต้ม ตามกฎใน seeds/scorecard_weights.csv
  1 แถว = 1 สินเชื่อ × 1 หน้าต่าง × 1 สัญญาณ  (รูปแบบยาว ใช้ตอบว่า "ทำไมได้เกรดนี้")
  กฎ: ในแต่ละสัญญาณ ไล่ rule_order จากน้อยไปมาก ข้อแรกที่เข้าเงื่อนไขได้แต้มนั้น
       ไม่เข้าข้อไหนเลย / ค่าเป็น null → 0 แต้ม
-#}

with v as (
    select * from {{ ref('int_loan_signal_values') }}
),

long_values as (
    select v.window_months, v.loan_id, s.signal_code, s.signal_value
    from v
    cross join lateral (
        values
            ('S01', v.s01_negative_txn::numeric),
            ('S02', v.s02_sanction_interest::numeric),
            ('S03', v.s03_min_balance::numeric),
            ('S04', v.s04_balance_cv::numeric),
            ('S05', v.s05_income_regularity::numeric),
            ('S06', v.s06_payment_burden::numeric),
            ('S07', v.s07_cash_ratio::numeric),
            ('S08', v.s08_balance_slope::numeric),
            ('S09', v.s09_account_age_days::numeric),
            ('S10', v.s10_fixed_obligation_ratio::numeric),
            ('S11', v.s11_district_stress::numeric),
            -- S12 ให้แต้มตามลำดับประเภทบัตร: none = 0, junior = 1, classic = 2, gold = 3
            ('S12', case v.s12_card_type when 'none' then 0 when 'junior' then 1
                                         when 'classic' then 2 when 'gold' then 3 end::numeric)
    ) as s(signal_code, signal_value)
),

rules as (
    select * from {{ ref('scorecard_weights') }}
),

matched as (
    select distinct on (lv.window_months, lv.loan_id, lv.signal_code)
        lv.window_months,
        lv.loan_id,
        lv.signal_code,
        lv.signal_value,
        r.rule_order        as matched_rule_order,
        r.rule_description  as matched_rule,
        coalesce(r.points, 0) as points
    from long_values lv
    left join rules r
      on  r.signal_code = lv.signal_code
      and {{ rule_match('lv.signal_value', 'r.operator', 'r.threshold') }}
    order by lv.window_months, lv.loan_id, lv.signal_code, r.rule_order nulls last
)

select
    m.window_months,
    m.loan_id,
    m.signal_code,
    n.signal_name,
    m.signal_value,
    m.matched_rule_order,
    m.matched_rule,
    m.points
from matched m
left join (select distinct signal_code, signal_name from rules) n
  on n.signal_code = m.signal_code
