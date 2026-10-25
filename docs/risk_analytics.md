# งานคนที่ 4 · Risk Analytics (dbt)

Signals S01–S12 → แต้ม → Risk Score → Risk Grade A–E → Backtest → Watchlist

## ไฟล์

```
dbt/credit_dw/
├─ seeds/
│  ├─ scorecard_weights.csv     กฎแต้มของแต่ละสัญญาณ
│  └─ risk_grade_bands.csv      ช่วงคะแนน → เกรด A–E
├─ macros/                      risk_helpers.sql (rule_match), test_unique_combination.sql
├─ models/risk/
│  ├─ inputs/        input_*    → schema staging · adapter บาง ๆ ครอบ stg_* / dim_* ของคนที่ 2
│  ├─ intermediate/  int_*      → schema staging · หน้าต่าง 3/6/12 เดือน, ค่าสัญญาณ, แต้ม
│  └─ marts/                    → schema mart
│        fct_loan_signals, mart_backtest_grade, mart_backtest_summary, mart_window_comparison,
│        mart_signal_good_vs_bad, mart_payment_burden_curve, agg_district_risk, mart_watchlist
└─ tests/risk/                  singular tests 6 ตัว
```

## รัน

ใช้ stack ของทีม (`docker compose up -d --build` ที่ root ของ repo) แล้ว trigger DAG `berka_full_load`
ซึ่งรัน `dbt build` ทั้งโปรเจกต์ รวมงานคนที่ 4 ด้วย

รันเฉพาะส่วนนี้:
```bash
docker compose exec airflow-scheduler bash -c "cd /opt/airflow/dbt/credit_dw && dbt build --select +tag:risk_analytics --profiles-dir /opt/airflow/dbt_root"
```
(`+` = build staging / dims ที่ต้องใช้ก่อน)

ดูผล:
```sql
select * from mart.mart_backtest_grade where backtest_period = 'all';
select * from mart.mart_backtest_summary;
select * from mart.mart_window_comparison;
select * from mart.mart_watchlist;
select loan_id, window_months, risk_score, risk_grade, score_reasons
from mart.fct_loan_signals where loan_id = 6111;
```

## Input มาจากไหน

| input | อ่านจาก | TODO |
|---|---|---|
| `input_loans` | `stg_loan` | เปลี่ยนเป็น `fct_loan_lifecycle` เมื่อคนที่ 3 พร้อม |
| `input_transactions` | `stg_trans` (ใช้รหัสเช็ก `*_code`) | เปลี่ยนเป็น `fct_transaction` เมื่อคนที่ 3 พร้อม |
| `input_accounts` | `dim_account` | — |
| `input_districts` | `dim_district` (SCD2 ปี 95 / 96) | — |
| `input_owner_cards` | `dim_card` | — |

โมเดลใน intermediate / marts ไม่ต้องแก้ตอนสลับ input ขอแค่ชื่อคอลัมน์ของ input เหมือนเดิม

## fct_loan_signals

- grain = **1 สินเชื่อ × 1 หน้าต่าง** (682 × 3 = 2,046 แถว) ตาม ERD
- `is_main_window = true` คือหน้าต่างที่ใช้ตัดเกรดจริง (`var signal_window_months`, ค่าเริ่มต้น 6 เดือน) — mart อื่นทุกตัวกรองด้วยคอลัมน์นี้
- คอลัมน์สัญญาณตาม ERD: `s01_negative_txn`, `s02_sanction_interest`, `s03_min_balance`, `s04_balance_cv`,
  `s05_income_regularity`, `s06_payment_burden`, `s07_cash_ratio`, `s08_balance_slope`, `s09_account_age_days`,
  `s10_fixed_obligation_ratio`, `s11_district_stress`, `s12_card_type` + แต้ม `pts_s01..pts_s12`
- `risk_score`, `risk_grade` ห้ามเปลี่ยนชื่อ คนที่ 3 ใช้ทำ KPI
- ยังไม่มี `loan_sk` เพราะ `fct_loan_lifecycle` ยังไม่มี — ใช้ `loan_id` ไปก่อน

## ผลล่าสุด (หน้าต่าง 6 เดือน, ข้อมูลจริง 682 สัญญา)

| เกรด | จำนวนสัญญา | หนี้เสีย | อัตรา |
|---|---|---|---|
| A | 236 | 2 | 0.8% |
| B | 195 | 12 | 6.2% |
| C | 120 | 11 | 9.2% |
| D | 80 | 19 | 23.8% |
| E | 51 | 32 | 62.7% |

- capture@20% (R006) = 67.1% · lift (R007) = 3.37
- หน้าต่าง 3 / 6 / 12 เดือน (Q5): capture 59.2% / 67.1% / 69.7%
- Watchlist (Q7) = 52 สัญญา · วงเงินรวม 10,163,676 CZK (R008) · **ยอดคงค้างรวม 5,446,903 CZK**

ตัวเลขต่ำกว่ารอบแรก (capture 72.4%) เพราะ S10 เดิมใช้ตาราง `order` ซึ่งเป็นภาพปลายปี 1998 (เห็นข้อมูลหลังวันกู้)
ตอนนี้ S10 คำนวณจากรายการตัดโอนประจำ **ในหน้าต่างก่อนวันกู้** แทน — ตัวเลขชุดนี้จึงไม่มีข้อมูลรั่ว

## ปรับแต้ม / เกรด โดยไม่แตะ SQL

1. แก้ `seeds/scorecard_weights.csv` หรือ `seeds/risk_grade_bands.csv`
2. `dbt build --select +tag:risk_analytics`

กฎแต้ม: ในแต่ละสัญญาณ ไล่ `rule_order` จากน้อยไปมาก **ข้อแรกที่เข้าเงื่อนไขได้แต้มนั้น** ไม่เข้าข้อไหนเลย = 0 แต้ม

ปรับค่าอื่นผ่าน vars ได้ เช่น `--vars "{signal_window_months: 12}"`

## ข้อควรรู้

- **S10** = ยอดตัดโอนประจำ (POJISTNE / SIPO / LEASING) ในหน้าต่าง ÷ เงินเข้าในหน้าต่าง — ไม่ใช้ตาราง `order` เพราะไม่มีวันที่
- **S11** = อัตราว่างงานของเขต ณ วันกู้ (SCD2) × (เงินเดือนเฉลี่ยทุกเขต ÷ เงินเดือนของเขต) — ว่างงานที่ถ่วงด้วยรายได้ เป็นสัญญาณอ่อน (แต้มน้อย)
- **S12** แสดงประเภทบัตรตาม ERD แต่แต้มให้แค่ "ไม่มีบัตร +3" เพราะมีสินเชื่อแค่ 36 สัญญาที่มีบัตรก่อนวันกู้ และไม่มีหนี้เสียเลย แยกแต้มตามประเภทบัตรไม่ได้
- **is_thin_file** = มีรายการไม่ครบทุกเดือนในหน้าต่าง (45 สัญญาในหน้าต่าง 6 เดือน) สัญญาณคำนวณจากข้อมูลน้อย กลุ่มนี้คะแนนเฉลี่ยสูงกว่าอยู่แล้ว (S09 บัญชีใหม่) จึงไม่ได้ปรับแต้มเพิ่ม
- **Watchlist** `outstanding_amount` = amount − ค่างวด × งวดที่จ่ายแล้ว (นับรายการ UVER หลังวันกู้) ณ วันสุดท้ายของข้อมูล — ใช้ข้อมูลหลังวันกู้ได้เพราะเป็นมุมมองปัจจุบัน ไม่ได้ใช้ให้คะแนน
- **agg_district_risk** ใช้ชื่อตามแผน (หัวข้อ 6.3) และทำ roll-up district → region ด้วย GROUPING SETS — ถ้าคนที่ 3 จะดูแลต่อ ย้ายไฟล์ได้เลย ไม่ต้องทำซ้ำ
- backtest train / test ใช้แต้มชุดเดียวกัน (ตั้งจากข้อมูลทั้งหมด) จึงไม่ใช่ out-of-sample แท้

## ยังไม่ได้ทำ (ตามแผน)

- Metabase dashboards 5 ชุด + Metabase models (โฟลเดอร์ `metabase/`)
- `docs/findings_q1_q7.md` สรุปผลวิเคราะห์ Q1–Q7 + EDA
