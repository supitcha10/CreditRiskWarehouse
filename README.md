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

## โครงสร้าง (ตรงกับหัวข้อ 10 ใน Notion — [n] = คนที่รับผิดชอบ)

```
credit-risk-dw/
├── docker-compose.yaml · dockerfile.airflow · .env.example   # [1] (ยังไม่มี)
├── sql/init/                 # [1] สร้าง DB credit_dw + schema raw/staging/core/mart
├── raw_data/                 # Berka CSV (ไม่ commit — .gitignore)
├── dags/                     # [1] berka_full_load · berka_time_machine · utils/load_raw.py
├── dbt_root/profiles.yml     # [1] ต่อ Postgres (override ด้วย env DBT_HOST/DBT_PORT/...)
├── dbt/credit_dw/
│   ├── dbt_project.yml
│   ├── macros/               # [2] parse_yymmdd · decode_birth_number · surrogate_key · generate_schema_name
│   ├── seeds/                # [2] czech_code_map · [3] metric_definition · [4] scorecard_weights
│   ├── snapshots/            # [2] snap_account_risk_tier
│   ├── models/
│   │   ├── sources.yml       # [2] raw.*
│   │   ├── staging/          # [2] stg_* 8 ตัว                    → schema staging
│   │   ├── intermediate/     # [2][3] int_account_risk_tier (ชั่วคราว)
│   │   └── marts/
│   │       ├── dims/         # [2] dim_* · bridge_account_client   → schema core
│   │       ├── facts/        # [3]
│   │       ├── aggregates/   # [3]
│   │       └── signals/      # [4]
│   └── tests/                # [3] singular tests
├── metabase/                 # [4]
├── scripts/                  # DEV ONLY: dev_load_raw.py · gen_data_dictionary.py
└── docs/
    ├── erd/                  # [2] .mmd + .png
    ├── data_dictionary.md    # [2]
    ├── data_profile.md       # [2]
    └── findings_q1_q7.md     # [4]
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
