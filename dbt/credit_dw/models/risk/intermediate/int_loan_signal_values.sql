{#-
  [คนที่ 4] ค่าดิบของสัญญาณ S01–S12 ต่อสินเชื่อ (ชื่อคอลัมน์ตาม ERD ในแผน)
  1 แถว = 1 สินเชื่อ × 1 หน้าต่าง (3/6/12 เดือน)  (ยังไม่แปลงเป็นแต้ม)
  S09, S11, S12 ไม่ขึ้นกับหน้าต่าง จึงมีค่าเท่ากันทุกหน้าต่าง

  S01 s01_negative_txn           จำนวนครั้งที่ยอดคงเหลือติดลบ
  S02 s02_sanction_interest      จำนวนครั้งที่โดนดอกเบี้ยปรับ (k_symbol = 'SANKC. UROK')
  S03 s03_min_balance            ยอดคงเหลือต่ำสุด
  S04 s04_balance_cv             ความผันผวนของยอดสิ้นเดือน (CV = stddev / mean)
  S05 s05_income_regularity      สัดส่วนเดือนที่มีเงินเข้า (ไม่นับดอกเบี้ยรับ UROK)
  S06 s06_payment_burden         ค่างวด ÷ เงินเข้าเฉลี่ยต่อเดือน
  S07 s07_cash_ratio             สัดส่วนการถอนเงินสด (operation = 'VYBER') ต่อเงินออกทั้งหมด
  S08 s08_balance_slope          แนวโน้มยอดสิ้นเดือน (slope ต่อเดือน)
  S09 s09_account_age_days       อายุบัญชี ณ วันกู้ (วัน)
  S10 s10_fixed_obligation_ratio ยอดตัดโอนประจำในหน้าต่าง (POJISTNE / SIPO / LEASING) ต่อเดือน ÷ เงินเข้าเฉลี่ยต่อเดือน
                                 ไม่ใช้ตาราง order เพราะไม่มีวันที่ (เป็นภาพปลายปี 98 → ข้อมูลรั่ว)
  S11 s11_district_stress        อัตราว่างงานของเขต ณ วันกู้ (SCD2) × (เงินเดือนเฉลี่ยทุกเขต ÷ เงินเดือนเฉลี่ยของเขต)
                                 = ว่างงานที่ถ่วงด้วยรายได้: เขตเงินเดือนต่ำกว่าค่าเฉลี่ย ค่าจะสูงขึ้น
  S12 s12_card_type              ประเภทบัตรของเจ้าของบัญชีที่ออกก่อนวันกู้ (none / junior / classic / gold)

  is_thin_file = มีรายการไม่ครบทุกเดือนในหน้าต่าง (บัญชีใหม่) → สัญญาณคำนวณจากข้อมูลน้อย ให้ดูคู่กับ S09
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
        count(*) filter (where balance < 0)                                    as s01_negative_txn,
        count(*) filter (where k_symbol = 'SANKC. UROK')                       as s02_sanction_interest,
        min(balance)                                                           as s03_min_balance,
        count(distinct txn_month)                                              as n_months,
        count(distinct txn_month)
            filter (where signed_amount > 0 and coalesce(k_symbol, '') <> 'UROK') as n_income_months,
        sum(signed_amount)
            filter (where signed_amount > 0 and coalesce(k_symbol, '') <> 'UROK') as income_total,
        sum(amount) filter (where signed_amount < 0)                           as outflow_total,
        sum(amount) filter (where signed_amount < 0 and operation = 'VYBER')   as cash_withdrawal_total,
        sum(amount) filter (where signed_amount < 0
                            and k_symbol in ('POJISTNE', 'SIPO', 'LEASING'))   as fixed_obligation_total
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

districts as (
    select
        d.*,
        avg(d.avg_salary) over () as all_district_avg_salary
    from {{ ref('input_districts') }} d
),

cards as (
    select l.loan_id, max(c.card_type) as card_type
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
    coalesce(x.n_months, 0) < wn.window_months                        as is_thin_file,
    x.income_total / nullif(x.n_months, 0)                            as avg_monthly_income,
    d.unemployment_rate                                               as district_unemployment_rate,
    d.avg_salary                                                      as district_avg_salary,

    coalesce(x.s01_negative_txn, 0)                                   as s01_negative_txn,
    coalesce(x.s02_sanction_interest, 0)                              as s02_sanction_interest,
    x.s03_min_balance,
    m.s04_balance_cv,
    x.n_income_months::numeric / nullif(x.n_months, 0)                as s05_income_regularity,
    l.payments / nullif(x.income_total / nullif(x.n_months, 0), 0)    as s06_payment_burden,
    coalesce(x.cash_withdrawal_total, 0) / nullif(x.outflow_total, 0) as s07_cash_ratio,
    m.s08_balance_slope,
    (l.loan_date - a.account_open_date)                               as s09_account_age_days,
    coalesce(x.fixed_obligation_total, 0) / nullif(x.income_total, 0) as s10_fixed_obligation_ratio,
    d.unemployment_rate * d.all_district_avg_salary
        / nullif(d.avg_salary, 0)                                     as s11_district_stress,
    coalesce(c.card_type, 'none')                                     as s12_card_type

from loans l
cross join windows wn
left join txn_agg x        on x.loan_id = l.loan_id and x.window_months = wn.window_months
left join month_stats m    on m.loan_id = l.loan_id and m.window_months = wn.window_months
left join {{ ref('input_accounts') }} a on a.account_id = l.account_id
left join districts d
  on  d.district_id = a.district_id
  and l.loan_date between d.valid_from and d.valid_to
left join cards c          on c.loan_id = l.loan_id
