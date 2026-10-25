/*
  Risk tier ของแต่ละบัญชี ณ เดือน var('run_month') — ป้อนให้ snapshot snap_account_risk_tier
  กฎจากคนที่ 4 (Notion: "Risk Tier") — เช็กจากบนลงล่าง เจอข้อแรกที่จริงก็ให้สีนั้น
     Red   1) มีรายการที่ balance < 0 ในเดือนนั้น                          → negative_balance
           2) มีดอกเบี้ยปรับ (k_symbol = 'SANKC. UROK') ในเดือนนั้น           → sanction_interest
     Amber 3) เคยเป็น Red ใน 2 เดือนก่อนหน้า (m-1 หรือ m-2)                 → recent_red
           4) ยอดต่ำสุดของเดือน < 5,000                                      → low_min_balance
           5) ยอดสิ้นเดือนลดลงติดกัน 2 เดือน (m < m-1 < m-2) และยอดต่ำสุด < 10,000 → declining_low_balance
     Green    ไม่เข้าข้อไหนเลย                                              → ok
  ข้อยกเว้น: ข้อ 4–5 ไม่ใช้กับ 3 เดือนแรกนับจากเดือนแรกที่บัญชีมีรายการ
  ยอดสิ้นเดือน = balance ของรายการสุดท้ายในเดือน (วันล่าสุด แล้ว trans_id มากสุด) ตามนิยามของคนที่ 4
  ใช้แค่ข้อมูลเดือนนั้นและเดือนก่อนหน้า (ไม่มี look-ahead) → ใช้ใน Time Machine ได้

  - เดือน m-1 / m-2 นับตามปฏิทิน: ถ้าเดือนนั้นบัญชีไม่มีรายการ ถือว่า "ไม่รู้" → ข้อ 3/5 ไม่เป็นจริง
  - บัญชีที่ไม่มีรายการในเดือน run_month จะไม่อยู่ในผลลัพธ์ → snapshot เก็บ tier ล่าสุดไว้ตามเดิม
  TODO: เมื่อ fct_account_month (คนที่ 3) พร้อม ให้ CTE monthly อ่านจากตารางนั้นแทน stg_trans
*/
{% set run_month = var('run_month') %}

with trans as (
    select account_id, trans_month, trans_date, trans_id, balance_after, k_symbol_code
    from {{ ref('stg_trans') }}
    where trans_month <= '{{ run_month }}'::date
),

monthly as (
    select
        account_id,
        trans_month,
        min(balance_after)                                                   as min_balance,
        (array_agg(balance_after order by trans_date desc, trans_id desc))[1] as closing_balance,
        bool_or(balance_after < 0)                                           as has_negative_balance,
        bool_or(k_symbol_code = 'SANKC. UROK')                               as has_sanction_interest
    from trans
    group by account_id, trans_month
),

with_history as (
    select
        m.*,
        m.has_negative_balance or m.has_sanction_interest                    as is_red_condition,
        min(m.trans_month) over (partition by m.account_id)                  as first_month,
        p1.closing_balance                                                   as closing_m1,
        p2.closing_balance                                                   as closing_m2,
        coalesce(p1.has_negative_balance or p1.has_sanction_interest, false)
          or coalesce(p2.has_negative_balance or p2.has_sanction_interest, false) as red_in_prev_2
    from monthly m
    left join monthly p1 on p1.account_id = m.account_id
                        and p1.trans_month = (m.trans_month - interval '1 month')::date
    left join monthly p2 on p2.account_id = m.account_id
                        and p2.trans_month = (m.trans_month - interval '2 month')::date
),

current_month as (
    select
        *,
        trans_month >= (first_month + interval '3 month')::date              as past_first_3_months
    from with_history
    where trans_month = '{{ run_month }}'::date
)

select
    account_id,
    trans_month                                                              as as_of_month,
    case
        when has_negative_balance                                            then 'Red'
        when has_sanction_interest                                           then 'Red'
        when red_in_prev_2                                                   then 'Amber'
        when past_first_3_months and min_balance < 5000                      then 'Amber'
        when past_first_3_months and closing_balance < closing_m1
             and closing_m1 < closing_m2 and min_balance < 10000             then 'Amber'
        else 'Green'
    end                                                                      as risk_tier,
    case
        when has_negative_balance                                            then 'negative_balance'
        when has_sanction_interest                                           then 'sanction_interest'
        when red_in_prev_2                                                   then 'recent_red'
        when past_first_3_months and min_balance < 5000                      then 'low_min_balance'
        when past_first_3_months and closing_balance < closing_m1
             and closing_m1 < closing_m2 and min_balance < 10000             then 'declining_low_balance'
        else 'ok'
    end                                                                      as tier_reason,
    min_balance,
    closing_balance
from current_month
