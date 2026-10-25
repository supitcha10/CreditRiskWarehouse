{#-
  [คนที่ 4] Q6: เส้นโค้งอัตราหนี้เสียตามภาระผ่อน (S06 = ค่างวด ÷ เงินเข้าเฉลี่ยต่อเดือน)
  1 แถว = 1 ช่วงของ S06  (หน้าต่างหลัก 6 เดือน)
  ใช้หาจุดกระโดด: ภาระผ่อนเกินเท่าไรแล้วหนี้เสียพุ่ง
  ช่วงเป็นแบบ "รวมขอบล่าง ไม่รวมขอบบน" เช่น 0.10–0.15 = 0.10 ≤ S06 < 0.15
-#}

with f as (
    select loan_id, is_bad, amount, s06_payment_burden as s06
    from {{ ref('fct_loan_signals') }}
    where is_main_window
),

banded as (
    select
        f.*,
        case
            when s06 is null  then 99
            when s06 < 0.05   then 1
            when s06 < 0.10   then 2
            when s06 < 0.15   then 3
            when s06 < 0.20   then 4
            when s06 < 0.25   then 5
            when s06 < 0.30   then 6
            when s06 < 0.40   then 7
            when s06 < 0.50   then 8
            else 9
        end as band_order
    from f
)

select
    band_order,
    case band_order
        when 1  then '0.00-0.05'
        when 2  then '0.05-0.10'
        when 3  then '0.10-0.15'
        when 4  then '0.15-0.20'
        when 5  then '0.20-0.25'
        when 6  then '0.25-0.30'
        when 7  then '0.30-0.40'
        when 8  then '0.40-0.50'
        when 9  then '0.50+'
        else 'no income data'
    end                                                     as s06_band,
    count(*)                                                as n_loans,
    count(*) filter (where is_bad)                          as n_bad,
    round(100.0 * count(*) filter (where is_bad) / count(*), 1) as bad_rate_pct,
    round(min(s06), 3)                                      as min_s06,
    round(max(s06), 3)                                      as max_s06,
    sum(amount)                                             as total_amount
from banded
group by band_order
order by band_order
