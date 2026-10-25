{#-
  [คนที่ 4] ค่าดิบของสัญญาณ S01–S12 ต่อสินเชื่อ
  1 แถว = 1 สินเชื่อ × 1 หน้าต่าง (3/6/12 เดือน)  (ยังไม่แปลงเป็นแต้ม)
  S09, S11, S12 ไม่ขึ้นกับหน้าต่าง จึงมีค่าเท่ากันทุกหน้าต่าง

  S01 จำนวนครั้งที่ยอดคงเหลือติดลบ
  S02 จำนวนครั้งที่โดนดอกเบี้ยปรับ (k_symbol = 'SANKC. UROK')
  S03 ยอดคงเหลือต่ำสุด
  S04 ความผันผวนของยอดสิ้นเดือน (CV = stddev / mean)
  S05 สัดส่วนเดือนที่มีเงินเข้า (ไม่นับดอกเบี้ยรับ UROK)
  S06 ค่างวด ÷ เงินเข้าเฉลี่ยต่อเดือน
  S07 สัดส่วนการถอนเงินสด (operation = 'VYBER') ต่อเงินออกทั้งหมด
  S08 แนวโน้มยอดสิ้นเดือน (slope ต่อเดือน)
  S09 อายุบัญชี ณ วันกู้ (วัน)
  S10 ยอดโอนประจำ (ไม่นับ UVER = ค่างวดของสินเชื่อนี้เอง) ÷ เงินเข้าเฉลี่ยต่อเดือน
  S11 อัตราว่างงานของเขต ณ ปีที่กู้ (กู้ ≤ 1995 ใช้ค่าปี 95, หลังจากนั้นใช้ปี 96)
  S12 มีบัตรที่ออกก่อนวันกู้ไหม (1 = มี, 0 = ไม่มี)
-#}

{%- set windows = var('signal_windows', [3, 6, 12]) -%}

with loans as (
    select * from {{ ref('input_loans') }}
),

windows as (
    select unnest(array[{{ windows | join(', ') }}]) as window_months
),

w as (
    select * from {{ ref('int_loan_txn_window') }}
),

txn_agg as (
    select
        loan_id,
        window_months,
        count(*) filter (where balance < 0)                                    as s01_negative_balance_count,
        count(*) filter (where k_symbol = 'SANKC. UROK')                       as s02_sanction_interest_count,
        min(balance)                                                           as s03_min_balance,
        count(distinct txn_month)                                              as n_months,
        count(distinct txn_month)
            filter (where signed_amount > 0 and coalesce(k_symbol, '') <> 'UROK') as n_income_months,
        sum(signed_amount)
            filter (where signed_amount > 0 and coalesce(k_symbol, '') <> 'UROK') as income_total,
        sum(amount) filter (where signed_amount < 0)                           as outflow_total,
        sum(amount) filter (where signed_amount < 0 and operation = 'VYBER')   as cash_withdrawal_total
    from w
    group by loan_id, window_months
),

month_end as (
    -- ยอดคงเหลือ ณ รายการสุดท้ายของแต่ละเดือน
    select distinct on (loan_id, window_months, txn_month)
        loan_id, window_months, txn_month, balance
    from w
    order by loan_id, window_months, txn_month, txn_date desc, trans_id desc
),

month_end_idx as (
    select
        loan_id,
        window_months,
        balance,
        (row_number() over (partition by loan_id, window_months order by txn_month) - 1) as t
    from month_end
),

month_stats as (
    select
        loan_id,
        window_months,
        stddev_samp(balance) / nullif(avg(balance), 0)   as s04_balance_cv,
        coalesce(regr_slope(balance, t), 0)              as s08_balance_slope
    from month_end_idx
    group by loan_id, window_months
),

orders as (
    select account_id, sum(amount) as standing_order_total
    from {{ ref('input_standing_orders') }}
    where coalesce(k_symbol, '') <> 'UVER'
    group by account_id
),

cards as (
    select l.loan_id, max(c.card_type) as card_type_before_loan
    from loans l
    join {{ ref('input_owner_cards') }} c
      on c.account_id = l.account_id
     and c.card_issued_date < l.loan_date
    group by l.loan_id
)

select
    wn.window_months,
    l.loan_id,
    l.account_id,
    a.district_id,
    l.loan_date,
    extract(year from l.loan_date)::int                               as loan_year,
    l.amount,
    l.duration,
    l.payments,
    l.status,
    (l.status in ('B', 'D'))                                          as is_bad,

    coalesce(x.n_months, 0)                                           as window_months_with_txn,
    x.income_total / nullif(x.n_months, 0)                            as avg_monthly_income,

    coalesce(x.s01_negative_balance_count, 0)                         as s01_negative_balance_count,
    coalesce(x.s02_sanction_interest_count, 0)                        as s02_sanction_interest_count,
    x.s03_min_balance,
    m.s04_balance_cv,
    x.n_income_months::numeric / nullif(x.n_months, 0)                as s05_income_month_ratio,
    l.payments / nullif(x.income_total / nullif(x.n_months, 0), 0)    as s06_payment_to_income,
    coalesce(x.cash_withdrawal_total, 0) / nullif(x.outflow_total, 0) as s07_cash_withdrawal_ratio,
    m.s08_balance_slope,
    (l.loan_date - a.account_open_date)                               as s09_account_age_days,
    coalesce(o.standing_order_total, 0)
        / nullif(x.income_total / nullif(x.n_months, 0), 0)           as s10_standing_order_to_income,
    case
        when extract(year from l.loan_date) <= 1995
        then coalesce(d.unemployment_rate_1995, d.unemployment_rate_1996)
        else d.unemployment_rate_1996
    end                                                               as s11_district_unemployment,
    case when c.loan_id is not null then 1 else 0 end                 as s12_has_card,
    coalesce(c.card_type_before_loan, 'none')                         as card_type_before_loan

from loans l
cross join windows wn
left join txn_agg x        on x.loan_id = l.loan_id and x.window_months = wn.window_months
left join month_stats m    on m.loan_id = l.loan_id and m.window_months = wn.window_months
left join {{ ref('input_accounts') }}  a on a.account_id = l.account_id
left join {{ ref('input_districts') }} d on d.district_id = a.district_id
left join orders o         on o.account_id = l.account_id
left join cards c          on c.loan_id = l.loan_id
