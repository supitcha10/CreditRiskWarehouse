# งานคนที่ 4 · Risk Analytics (dbt)

Signals S01–S12 → แต้ม → Risk Score → Risk Grade A–E → Backtest → Watchlist

## ไฟล์ที่มีในชุดนี้

```
credit-risk-dw/
├─ scripts/load_raw.py          โหลด dataset/*.csv เข้า schema raw
└─ dbt/credit_dw/
   ├─ dbt_project.yml              (ใช้ทดสอบเดี่ยว · ตอนรวมทีมเอาแค่ vars ทั้งหมด)
   ├─ profiles.example.yml
   ├─ seeds/
   │  ├─ scorecard_weights.csv     กฎแต้มของแต่ละสัญญาณ
   │  └─ risk_grade_bands.csv      ช่วงคะแนน → เกรด A–E
   ├─ macros/                      risk_helpers.sql, test_unique_combination.sql
   ├─ models/risk/
   │  ├─ inputs/        input_*    ★ จุดสลับ stub ↔ ตารางของคนที่ 2/3
   │  ├─ intermediate/  int_*   หน้าต่าง 6 เดือน, ค่าสัญญาณ, แต้ม
   │  └─ marts/                    fct_loan_signals, mart_backtest_grade,
   │                               mart_backtest_summary, mart_watchlist
   └─ tests/risk/                  singular tests 6 ตัว
```

## ลำดับการรัน (ทดสอบเดี่ยวบนเครื่องตัวเอง)

รันใน Anaconda Prompt หรือ PowerShell

**1. ติดตั้ง dbt** (ครั้งเดียว)
```
pip install dbt-postgres
```

**2. เปิด Postgres**
- ใช้ Docker stack ของคอร์ส (container `dw_postgres` · จาก Windows ใช้ `localhost:25432`)

**3. โหลดข้อมูลดิบเข้า schema `raw`** (ถ้า raw loader ของคนที่ 1 ยังไม่พร้อม)
```
cd credit-risk-dw
python scripts/load_raw.py --dataset ../dataset
```
ต้องเห็น `raw.trans  1,056,320 rows` และ `raw.loan  682 rows`

**4. ตั้งค่าการเชื่อมต่อ**
```
cd dbt/credit_dw
copy profiles.example.yml profiles.yml
dbt debug --profiles-dir .
```
ต้องขึ้น `All checks passed!` (ถ้า user/password/port ไม่ตรง แก้ใน profiles.yml)

**5. โหลด seed (แต้ม + ช่วงเกรด)**
```
dbt seed --profiles-dir .
```

**6. สร้างตารางทั้งหมด + ทดสอบ**
```
dbt build --select tag:risk_analytics --profiles-dir .
```
`dbt build` = seed + run + test ตามลำดับ dependency ให้เอง

**7. ดูผล**
```sql
select * from analytics.mart_backtest_grade where backtest_period = 'all';
select * from analytics.mart_backtest_summary;
select * from analytics.mart_watchlist;
select loan_id, risk_score, risk_grade, status, score_reasons
from analytics.fct_loan_signals where loan_id = 6111;
```

## ผลที่ควรได้ (ทดสอบแล้วบน Postgres 16 กับข้อมูลจริง)

| เกรด | จำนวนสัญญา | หนี้เสีย | อัตรา |
|---|---|---|---|
| A | 238 | 2 | 0.8% |
| B | 180 | 8 | 4.4% |
| C | 145 | 14 | 9.7% |
| D | 68 | 17 | 25.0% |
| E | 51 | 35 | 68.6% |

- capture@20% (R006) = 72.4% · lift (R007) = 3.63
- Watchlist (Q7) = 45 สัญญา · วงเงินรวม 10,188,156 CZK (R008)
- สินเชื่อ #6111 = 67 แต้ม → E (`S04 +15, S03 +10, S10 +10, S06 +8, S07 +8, S08 +8, S09 +5, S12 +3`)
- tests ผ่านทั้ง 29 ตัว

ถ้าตัวเลขไม่ตรง ให้เช็กก่อนว่าโหลด raw ครบทุกแถว

## ปรับแต้ม / เกรด โดยไม่แตะ SQL

1. แก้ `seeds/scorecard_weights.csv` หรือ `seeds/risk_grade_bands.csv`
2. `dbt build --select tag:risk_analytics --profiles-dir .`

กฎแต้ม: ในแต่ละสัญญาณ ไล่ `rule_order` จากน้อยไปมาก **ข้อแรกที่เข้าเงื่อนไขได้แต้มนั้น** ไม่เข้าข้อไหนเลย = 0 แต้ม
(เปลี่ยนจากรูปแบบ min/max เดิมเป็น operator + threshold เพราะชัดกว่าเรื่องรวม/ไม่รวมขอบ)

ปรับค่าอื่นผ่าน vars ได้ เช่น
```
dbt build --select tag:risk_analytics --profiles-dir . --vars "{signal_window_months: 12}"
```

## ตอนต่อกับงานคนที่ 2 / 3

1. ตกลงชื่อตาราง/คอลัมน์ตามที่เขียนไว้หัวไฟล์ `models/risk/inputs/input_*.sql`
2. แก้ส่วน `{% else %}` ในไฟล์เหล่านั้นให้ชี้ตารางจริง (ตอนนี้ใส่ชื่อตัวอย่าง + TODO ไว้)
3. สลับ: `--vars "{use_stubs: false}"` หรือแก้ใน dbt_project.yml
4. โมเดลใน intermediate/ และ marts/ ไม่ต้องแก้

ตอนเอาเข้า repo ทีม: copy `models/risk/`, `tests/risk/`, `macros/` 2 ไฟล์, `seeds/` 2 ไฟล์
และเพิ่ม vars ทั้งหมด + config `risk:` ลงใน dbt_project.yml ของทีม (อย่าเอาไฟล์ทั้งไฟล์ไปทับ)

## ข้อควรรู้

- ช่วง train/test ใน backtest ใช้แต้มชุดเดียวกัน (ตั้งจากข้อมูลทั้งหมด) จึงไม่ใช่ out-of-sample แท้
  ตัวเลข test ในตารางนี้ (capture 83.3%, lift 4.21) ต่างจากรอบวิเคราะห์ใน Python ที่ตั้งแต้มจากปี 93–96 ก่อน
- S10 ใช้ตาราง order ที่ไม่มีวันที่ (ภาพ ณ ปลาย 1998) → เป็นค่าประมาณ
- S12 นับเฉพาะบัตรที่ออก **ก่อน** วันกู้ (กันข้อมูลรั่ว)
- `risk_score`, `risk_grade` ห้ามเปลี่ยนชื่อ คนที่ 3 ใช้ทำ KPI

---

## รันบน Docker (stack ที่มี dbt + pgAdmin + Metabase)

ใช้ stack เดิมของคอร์สได้เลย

**1. ดูชื่อ container** (PowerShell บน Windows)
```
docker ps
```
จดชื่อ container ของ Postgres และของ dbt (หรือ Airflow ถ้า dbt อยู่ในนั้น)

**2. เอาไฟล์คนที่ 4 ไปไว้ในโปรเจกต์ dbt ที่ container มองเห็น** (โฟลเดอร์ที่ mount เข้า container)
copy เฉพาะพวกนี้ไปไว้ในโปรเจกต์ dbt ของทีม
- `models/risk/` ทั้งโฟลเดอร์
- `tests/risk/` ทั้งโฟลเดอร์
- `macros/risk_helpers.sql`, `macros/test_unique_combination.sql`
- `seeds/scorecard_weights.csv`, `seeds/risk_grade_bands.csv`

แล้วเพิ่มใน `dbt_project.yml` ของทีม: ส่วน `vars` และส่วน `risk:` ใต้ `models:` กับ seed 2 ตัวใต้ `seeds:`
**ชื่อใต้ `models:` / `seeds:` ต้องเป็นชื่อโปรเจกต์ของทีม** (ตรงกับบรรทัด `name:` บนสุด) ไม่จำเป็นต้องเป็น `credit_dw`

**3. โหลดข้อมูลดิบ** (ถ้ายังไม่มี schema `raw` จาก loader ของคนที่ 1) — รันจาก Windows
```
pip install psycopg2-binary
python scripts/load_raw.py --dataset ../dataset --host localhost --port <port ที่ map ออกมา> --user <user> --password <password> --dbname <db>
```
port ดูได้จาก `docker ps` ช่อง PORTS เช่น `0.0.0.0:5433->5432/tcp` = ใช้ 5433
ถ้าใช้ loader ของคนที่ 1 แทน: เช็กว่าชื่อ schema ตรงกับ `raw_schema` และชื่อคอลัมน์เป็นตัวพิมพ์เล็ก

**4. รัน dbt ใน container**
```
docker exec -it <ชื่อ container dbt> bash
cd <path ของโปรเจกต์ dbt ใน container>
dbt debug
dbt build --select tag:risk_analytics
```
ถ้า container ใช้ profiles ของทีมอยู่แล้ว ไม่ต้องแก้อะไร · ถ้ายังไม่มี ใช้ `profiles.docker.example.yml`
(host = ชื่อ service ของ Postgres ไม่ใช่ localhost)

**5. ดูผลใน pgAdmin**
Schemas → `analytics` → Tables → คลิกขวา Refresh → เปิด `mart_backtest_grade`, `mart_watchlist`
(ตอนเพิ่ม server ใน pgAdmin ที่อยู่ใน Docker ให้ใส่ host = ชื่อ service ของ Postgres)

**6. ทำ dashboard ใน Metabase**
Admin → Databases → database นี้ → **Sync database schema now** แล้วสร้าง Question
- `mart_backtest_grade` (filter backtest_period = all) → กราฟแท่ง bad_rate_pct ตาม risk_grade
- `mart_backtest_summary` → ตัวเลข capture_top20_pct (R006), lift_top20 (R007)
- `mart_watchlist` → ตาราง + ตัวเลขรวม sum(amount) (R008)
- `fct_loan_signals` → จำนวนสัญญาต่อเกรด, filter ตาม loan_id ดู score_reasons

---

## Metabase dashboards ตามแผน (5 อัน)

ดูวิธีสร้างทุกการ์ด + สูตรคำนวณ + SQL + ตัวเลขที่ควรเห็น ใน **`DASHBOARD_GUIDE.md`**
