# Credit Risk Signal Analytics Warehouse

Data Warehouse สำหรับระบบเตือนภัยสินเชื่อ บน **Berka Dataset** (ธนาคารเช็ก 1993–1998)
Stack: Docker Compose · PostgreSQL 16 · dbt · Apache Airflow (+ Cosmos) · Metabase · แบบ **ELT** (`raw` → `staging` → `core` → `mart`)

## สถานะ

| ส่วน | เจ้าของ | สถานะ |
|---|---|---|
| Docker stack · raw loader · Airflow DAGs | คนที่ 1 | ⏳ |
| **Staging · Dimensions · Bridge · SCD2 · Risk tier snapshot** | **คนที่ 2** | ✅ `dbt build` ผ่าน 110/110 บนข้อมูลจริง |
| Facts · CUBE · KPI layer · Tests | คนที่ 3 | ⏳ |
| Signals · Scorecard · Watchlist · Dashboards | คนที่ 4 | ⏳ |

## โครงสร้าง

```
raw_data/                 Berka 8 ไฟล์ (ไม่ commit — โหลดจาก Kaggle เอง)
dbt_root/profiles.yml     ต่อ Postgres (ค่า default ตาม docker-compose, override ด้วย env DBT_HOST/DBT_PORT/...)
dbt/credit_dw/
  macros/                 parse_yymmdd · birth_gender/birth_date · surrogate_key · generate_schema_name
  seeds/                  czech_code_map.csv (แปลรหัสเช็ก + flag สัญญาณ)
  models/sources.yml      ตาราง raw.*
  models/staging/         stg_* 8 ตัว                        → schema staging
  models/intermediate/    int_account_risk_tier               → schema staging
  models/marts/dims/      dim_* · bridge_account_client       → schema core
  snapshots/              snap_account_risk_tier              → schema core
scripts/
  dev_load_raw.py         DEV ONLY: โหลด CSV → raw.* (ใช้ระหว่างรอ loader จริงของคนที่ 1)
  gen_data_dictionary.py  สร้าง docs/data_dictionary.md จาก DB จริง
docs/                     data_profile.md · data_dictionary.md
erd/                      ERD (.mmd + .png)
```

## วิธีรัน (ส่วนของคนที่ 2)

```bash
# 1) โหลดข้อมูลดิบเข้า raw (ชั่วคราว จนกว่า DAG ของคนที่ 1 จะพร้อม)
python scripts/dev_load_raw.py raw_data/

# 2) สร้างทุกอย่าง + รัน test
export DBT_PROFILES_DIR=$PWD/dbt_root
cd dbt/credit_dw
dbt seed
dbt build                 # seed → staging → snapshot → dims + tests

# 3) Time Machine: risk tier ทีละเดือน (ต้องเรียงเดือน)
dbt snapshot --select snap_account_risk_tier --vars "{'run_month': '1997-01-01'}"
dbt run      --select dim_account_risk_tier
```

## สิ่งที่ทีมต้องรู้ (สัญญากับคนที่ 3 และ 4)

- **Surrogate key** = `{{ surrogate_key(['natural_key']) }}` (md5) — fact ต้องใช้ macro นี้ให้ key ตรงกับ dim เช่น `surrogate_key(['account_id'])`
  - `dim_trans_type`: `surrogate_key(['type_code', 'operation_code', 'k_symbol_code'])`
  - บัญชีที่ไม่มีบัตร: `surrogate_key(['-1'])` (แถว `card_type = 'none'` ใน `dim_card`)
- **`dim_district` เป็น SCD2** — join แบบ point-in-time:
  `on d.district_id = a.district_id and l.loan_date between d.valid_from and d.valid_to`
- **`date_sk`** = `to_char(date, 'YYYYMMDD')::int`
- **balance:** ในวันเดียวกัน `trans_id` ไม่เรียงตามเวลา — อ่าน `docs/data_profile.md` ข้อ 6 ก่อนคิดยอดสิ้นเดือน
- **flag ของ `dim_trans_type`:** `is_income` ไม่รวมดอกเบี้ยธนาคาร · `is_cash_withdrawal` เฉพาะลูกค้าถอนเอง (ไม่รวมค่าธรรมเนียม)
- **กฎ risk tier ตอนนี้เป็นกฎชั่วคราว** (`int_account_risk_tier`) — รอคนที่ 4 ส่งกฎจริง และรอ `fct_account_month` ของคนที่ 3
