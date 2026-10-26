# สรุปงานคนที่ 3 — Facts, Aggregates, KPI และ Tests

ปรับปรุง: 26 ตุลาคม 2026 · โปรเจกต์ CreditRiskWarehouse

เอกสารนี้รวมขอบเขตงาน รายการไฟล์ นิยาม ผลตรวจ วิธีตรวจซ้ำ และข้อจำกัดของส่วนที่ 3
โดยเก็บ SQL ตรวจรับและผล JSON ล่าสุดไว้ในภาคผนวกของไฟล์นี้
อ้างอิงแผน CR-20–25, CR-31 และ CR-39 ตามเอกสารส่งมอบเดิม ไม่ได้อ่านหรือปรับสถานะ Notion โดยตรง

## 1. สถานะปัจจุบัน

Build และ automated tests ในฐาน QA ผ่าน โดยยังมีข้อจำกัดด้าน balance และความครบของ KPI/snapshot
ผลตรวจยืนยันการทำงานของโค้ด ไม่ได้ยืนยันว่าปัญหาคุณภาพข้อมูลต้นทางถูกแก้หมดหรือ dashboard เชื่อมต่อครบแล้ว

| รายการ | ผลตรวจล่าสุด |
|---|---|
| ฐานข้อมูล | `credit_dw_transaction_qa` แยกจากฐานหลัก `credit_dw` |
| เดือนตัดข้อมูล | `run_month: 1998-12-01` รวมข้อมูลก่อน 1999-01-01 |
| เวลารายงานสุดท้าย | 2026-10-26 15:15:05 UTC / 22:15:05 เวลาไทย |
| dbt build nodes สำเร็จ | 40 |
| Tests ผ่าน | 233 |
| Warning tests | 2 |
| Fail / Error / Skipped | 0 / 0 / 0 |
| Exit code | 0 |
| `automated_checks_passed` | `true` |
| `ready_for_handoff` ในรายงานเดิม | `false` สคริปต์เดิมตั้งไว้ให้ทบทวนข้อจำกัดและงานส่งต่อก่อนรับงาน |

ตัวเลข dbt รวม dependencies ที่เลือกด้วย `+tag:role3` จึงไม่ใช่จำนวนไฟล์ที่คนที่ 3 สร้างเพียงอย่างเดียว
รายงาน JSON ฉบับเต็มอยู่ท้ายเอกสาร ไม่ต้องพึ่งไฟล์รายงานเดิม

## 2. สิ่งที่ทำครบในโค้ด

| หัวข้อ | Relation | Grain / พฤติกรรม |
|---|---|---|
| Transaction fact | `core.fct_transaction` | 1 แถวต่อ `trans_id`; incremental แทนที่เดือนที่รัน |
| Periodic snapshot | `core.fct_account_month` | 1 บัญชี × เดือน ตั้งแต่เปิดบัญชีถึง cutoff รวมเดือนที่ไม่มีรายการ |
| Accumulating snapshot | `core.fct_loan_lifecycle` | 1 สินเชื่อ; rebuild milestones และยอดชำระถึง cutoff |
| Standing order fact | `core.fct_standing_order` | 1 คำสั่งโอนประจำจากต้นทาง เป็น inventory ไม่มี effective dates |
| CUBE | `mart.agg_bad_rate_cube` | region × card type × duration พร้อม `grouping_mask` |
| Roll-up | `mart.agg_district_loan_rollup` | district → region พร้อมค่าเฉลี่ยสถิติที่ถ่วงด้วยประชากร |
| KPI layer | `staging.metric_definition`, `mart.mart_metrics` | R001–R010 แยกเดือน หน้าต่าง และ cohort |
| Balance diagnostics | `mart.mart_balance_quality` | แถวบัญชี–เดือนที่ balance ไม่กระทบยอด |
| Tests | SQL และ YAML ใน dbt | ตรวจ grain, FK, counts, source reconciliation, cutoff, aggregates และ KPI |

### การแก้ไขสำคัญระหว่างตรวจ

1. แก้ roll-up ที่เกิด `integer out of range` โดย cast `avg_salary` เป็น numeric **ก่อนคูณ** inhabitants
   ป้องกันทั้ง overflow ระหว่างคูณและการตัดทศนิยมระหว่างหาร
2. ขยาย `dim_date` จาก 1998-12-31 ให้ครอบคลุม scheduled maturity สูงสุดจาก `stg_loan`
   ปัจจุบันถึง 2003-12-08 รวม 3,994 วัน ใช้ staging เพื่อไม่ให้เกิดวงจร dimension → fact → dimension
3. เปลี่ยน maturity-date relationships จาก warning เป็น error test; วันที่ขาดลดจากสินเชื่อ 448 สัญญาเหลือ 0
4. R004 ใช้ S06 ที่ไม่เป็น NULL และไม่ติด `is_thin_file`; ถ้าประชากรใน cohort/window ไม่ครบ ให้ KPI เป็น NULL
5. R010 ให้ KPI เป็น NULL เมื่อ snapshot ครอบคลุมบัญชีไม่ครบ โดยยังแสดง `partial_history`
6. เพิ่ม regression test ป้องกันการแสดงค่าของ KPI ที่ไม่ครบ และทดลองข้อมูลผิดพร้อม rollback
7. ทดลอง balance-chain/income-first โดยไม่เปลี่ยน facts; ผลไม่เพียงพอที่จะรับรองยอดใหม่ จึงเก็บนิยามเดิม

## 3. นิยามที่ต้องรักษา

### Transaction incremental

- `run_month` ต้องเป็นวันแรกของเดือนในรูป `YYYY-MM-01`
- Initial build / full-refresh โหลดประวัติทั้งหมดถึง cutoff ส่วน incremental โหลดเฉพาะเดือนที่เลือก
- pre-hook ลบแถวของเดือนนั้น และ `delete+insert` แทนที่ `trans_id` ใน transaction ของ model เดียวกัน
- staging ต้องมีข้อมูลเดือนที่รันครบ หากธุรกรรมย้ายเดือนให้ replay ทั้งเดือนเก่าและเดือนใหม่
- รันเดือนย้อนหลังไม่ได้ลบเดือนอนาคตที่เคยโหลดแล้ว หากต้อง rewind ให้ full-refresh ในฐาน QA
- `trans_id` มี unique index; `signed_amount` รวมเป็น flow ได้ แต่ `balance_after` ห้ามบวกข้ามเวลา
- หลังแก้ประวัติ transaction ต้อง rebuild snapshots/aggregates ที่เกี่ยวข้อง

### Periodic snapshot

- สร้าง calendar ของทุกบัญชี–เดือน แม้เดือนนั้นไม่มีธุรกรรม; rebuild เพื่อให้ historical corrections ส่งต่อได้
- Closing ใช้ balance ของรายการสุดท้ายเรียง `trans_date, trans_id`; ไม่ถือว่าเป็นหลักฐานลำดับเงินจริงในวันเดียวกัน
- Opening ใช้ closing เดือนก่อน หรืออนุมานจาก balance minus signed amount ของรายการแรกที่สังเกตได้
- เดือนว่างยกยอดล่าสุดที่ทราบ; ช่วงก่อนมีหลักฐาน balance ยังคง NULL ไม่สร้างยอดเป็นศูนย์
- Minimum ใช้ยอดหลังธุรกรรมต่ำสุด หรือยอดยกมาในเดือนว่าง ไม่ใช่ค่าเฉลี่ยถ่วงตามเวลา
- `n_negative_balance` นับธุรกรรม ไม่ใช่จำนวนวัน; เดือนว่างที่ยกยอดลบมาอาจมี flag ธุรกรรมติดลบเป็น false
- Inflow คือเครดิตทั้งหมด ส่วน income ใช้ flag ของ dim_trans_type ซึ่งไม่รวมดอกเบี้ยรับ UROK

### Lifecycle, standing orders และ geography

- Lifecycle ใช้ district version ณ วันกู้ และบัตรของ OWNER ที่ออกก่อนวันกู้
- `payments_made` = floor(ยอด UVER ฝั่งเงินออกสะสม / ค่างวด) จำกัดไม่เกิน duration
  เป็นงวดเทียบเท่าตามจำนวนเงิน ไม่ใช่จำนวนรายการหรือหลักฐานว่าจ่ายตรงเวลา
- มี `n_payment_transactions` และ `n_payment_months` แยกไว้ตรวจ
- `payments_expected` สมมติงวดแรกหนึ่งเดือนหลังวันกู้; scheduled maturity = วันกู้ + duration
  ไม่มีตาราง due dates ต้นทางให้ยืนยันสมมติฐานนี้
- A/B/C/D เป็นสถานะปลาย dataset (`status_basis=dataset_final`) ไม่ใช่สถานะ delinquency ที่ทราบจริงในอดีต
- Standing orders ไม่มีวันเริ่ม/สิ้นสุด จึงไม่ใช้ยืนยันภาระย้อนหลังหรือแทนธุรกรรมที่เกิดจริง
- CUBE ต้องเลือก `grouping_mask` ก่อนรวมยอด; 7 คือ grand total ห้าม SUM รวมทุก mask เข้าด้วยกัน
- Roll-up ใช้ district version ณ เดือนรายงาน ไม่ใช่ version ณ วันกู้ของ lifecycle
- สถิติ district ถูกนับครั้งเดียวต่อเขต ค่าเฉลี่ยระดับ region ถ่วงด้วยประชากร
  อัตราว่างงานถ่วงประชากรไม่ใช่อัตราที่คำนวณจากจำนวนแรงงานจริง
- ข้อมูลก่อนปี 1995 ใช้ proxy ปี 1995 และบางเขต impute จาก 1996 ตาม dimensions เดิม ต้องเปิดเผยสมมติฐาน

## 4. KPI R001–R010

`window_months=0` หมายถึงไม่ขึ้นกับหน้าต่าง หน้าต่าง risk คือ 3/6/12 เดือน
cohort คือ all/train/test โดย train ใช้ loan year ไม่เกิน `train_end_year` (default 1996)
ห้ามรวมค่าข้าม cohort หรือ window เพราะประชากรซ้อนกัน

| KPI | ความหมาย / ข้อจำกัด |
|---|---|
| R001 | อัตราสินเชื่อ B/D ต่อสินเชื่อทั้งหมด ใช้สถานะปลาย dataset |
| R002 | D ต่อสินเชื่อที่ยัง running C/D |
| R003 | วงเงินต้นเดิมของสินเชื่อ B/D ไม่ใช่ outstanding หรือ EAD จริง |
| R004 | ค่าเฉลี่ย payment burden S06; คืน NULL หาก valid non-thin features ไม่ครบกลุ่ม |
| R005 | สัดส่วนบัญชีเปิดแล้วที่มีธุรกรรม balance ติดลบในเดือนที่เลือก |
| R006 | Capture ของกลุ่ม top floor(n×20%) เรียง risk_score ลดหลั่น แล้ว loan_id |
| R007 | Lift ของกลุ่ม top20 เทียบ bad rate ทั้งกลุ่ม |
| R008 | วงเงินต้นเดิมของ watchlist ตาม status/grade ที่ตั้งค่า ไม่ใช่ outstanding จริง |
| R009 | เฉลี่ยข้ามเดือนของผลรวม month-end balance ข้ามบัญชี ไม่ใช่เฉลี่ยทุกแถวบัญชี–เดือน |
| R010 | จำนวน Red จาก observed risk-tier snapshot; คืน NULL เมื่อประชากรบัญชีไม่ครบ |

R006/R007 เทียบ summary ของคนที่ 4 เฉพาะเมื่อจำนวนประชากรตรงกัน เพราะ summary เดิมไม่มี cutoff
`warn_external_analytics_cutoff` ยังคงต้องใช้เตือนสินเชื่อจากอนาคตเมื่อรันย้อนหลัง
R004 ไม่แก้ source S06 หรือคะแนนคนที่ 4; thin-file flag วัดจำนวนเดือนที่มีธุรกรรม
ไม่ได้พิสูจน์ว่าข้อมูลต้นทางครบทุกวัน

## 5. ผลตรวจและระดับหลักฐาน

### จำนวนแถวและคีย์

| Fact | จำนวนแถว | จำนวน unique grain keys |
|---|---:|---:|
| Transaction | 1,056,320 | 1,056,320 |
| Periodic account-month | 185,615 | 185,615 |
| Loan lifecycle | 682 | 682 |
| Standing orders | 6,471 | 6,471 |

ผลรอบก่อนพบเดือนว่างใน periodic snapshot 558 แถว และ standing orders กระทบยอดต้นทางผ่าน
Roll-up มี 77 district + 8 region แต่ละระดับรวมสินเชื่อได้ 682 สัญญา; CUBE สร้างได้ 165 แถว
Tests ของ CUBE masks, roll-up totals, KPI coverage และ backtest comparison ผ่านในรอบรวม

### Incremental / full-refresh

- มีผลรอบก่อนที่ทดสอบรันซ้ำและ incremental/full-refresh equivalence ผ่าน
- ระหว่างตรวจปัญหา Docker ได้เทียบ fact กับ `role3_audit.tx_full_dec` โดยตรงและได้ `differing_rows=0`
  ทั้งสองฝั่งมี 1,056,320 unique non-NULL transaction IDs
- ผู้ใช้ยืนยันภายหลังว่า `differing_rows=0` และ `changed_historical_rows=0`
  จากชุดคำสั่งตรวจเดือนธันวาคมเทียบ baseline และประวัติก่อนธันวาคม
- ผลยืนยันจากผู้ใช้เป็นหลักฐานในบทสนทนา ไม่ได้อยู่ใน JSON ของสคริปต์ตรวจ QA เดิม
  รายงานนั้นตรวจ build/tests แต่ไม่ได้รัน scenario incremental/full-refresh ให้เอง

### Fault injection และการตรวจแบบ static

ทดลองใส่ค่าตัวเลขให้ R004 ที่ติด partial_history แล้วรัน SQL ของ
`assert_incomplete_metrics_are_null` ที่ compile จริง: baseline ผ่าน, จับค่าผิดได้,
rollback และตรวจซ้ำผ่าน ภาคผนวกเก็บผลเดิมไว้

ก่อน runtime เคยตรวจ Jinja SQL 33 ไฟล์, YAML 4 ไฟล์, refs resolve, model names ไม่ซ้ำ,
metric keys 10 ตัว และ Python syntax ผ่าน ตัวเลขนี้เป็นบันทึกรอบก่อนเพิ่ม regression test ล่าสุด
ไม่ใช่จำนวนไฟล์ทั้งหมดปัจจุบัน และไม่ใช้แทนผล execute บน PostgreSQL

## 6. ข้อจำกัด balance และผลทดลอง chain

สูตรตรวจคือ `closing_balance - opening_balance - net_flow`
warning test ใช้ `abs(difference)>0.01 CZK`; การทดลอง chain ใช้ 0.005 CZK
ข้อมูลรอบนี้ให้จำนวนแถวต่างกัน 64,297 แถวเหมือนกันทั้งสองเกณฑ์ แต่ไม่ควรสรุปว่าเกณฑ์เท่ากันโดยทั่วไป

| กลุ่ม balance gap ในโมเดลปัจจุบัน | บัญชี–เดือน | absolute gap สูงสุด |
|---|---:|---:|
| เกิน 0.01 ถึง 1 CZK | 37,733 | 1.00 CZK |
| เกิน 1 CZK | 26,564 | 112,137.00 CZK |
| รวม | 64,297 | — |

balance เป็น semi-additive และลำดับ trans_id ไม่พิสูจน์ลำดับเงินจริงภายในวัน
ความละเอียดเงินอาจมีผล แต่ยังไม่มีหลักฐานว่าส่วนต่างทั้งหมดเป็น rounding
จึงไม่แก้ยอดต้นฉบับหรือเพิ่ม tolerance เพียงเพื่อให้ warning หาย
ยอด closing ที่ต่างกันมีผลต่อ R009 และการเทียบกับ S04/S08 ของคนที่ 4

### ทดลองหา opening/closing ด้วยโซ่ balance

ใช้ `balance_before = balance_after - signed_amount` เชื่อม endpoints ภายในบัญชี–วัน
และทดลอง fallback แบบเงินเข้าก่อนเฉพาะใน SQL ชั่วคราว ไม่เปลี่ยน facts

| ตัวชี้วัด | จำนวน |
|---|---:|
| Account-days ทั้งหมด | 814,768 |
| วันที่ opening/closing candidate values อย่างละหนึ่ง | 812,168 |
| วันที่อย่างน้อยหนึ่งด้านไม่มี candidate | 20 |
| วันที่อย่างน้อยหนึ่งด้านมีหลาย candidate values | 2,580 |
| ขอบเขตระหว่าง observed days ที่เทียบได้ | 805,126 |
| ขอบเขตที่ต่างเกิน 0.005 CZK | 44,433 |
| ขอบเขตที่ต่างไม่เกิน 0.005 CZK | 760,693 |
| Unique-end days ที่ net flow ภายในวันไม่ตรง | 0 |
| Monthly gaps ก่อนทดลอง | 64,297 |
| Monthly gaps หลังทดลอง chain + fallback | 45,219 |
| Gaps ที่ยังอยู่แม้ทุก active day ในเดือนมี unique endpoint values | 43,254 |
| Gaps ในเดือนที่มี ambiguous endpoint values | 1,965 |

ขอบเขตวันที่เทียบได้และยังต่างทั้งหมดอยู่ภายใน 1 CZK แต่ไม่ได้พิสูจน์สาเหตุว่าเป็น rounding
unique endpoint values ไม่ได้พิสูจน์ graph connectivity หรือความถูกต้องของลำดับธุรกรรม
ผลยังไม่รองรับข้อสรุปว่าเหลือเฉพาะวันที่กำกวม จึงไม่สร้าง `int_account_day_balance`
หรือเพิ่ม flag `is_month_chain_resolved` ที่อาจทำให้ผู้ใช้เข้าใจว่าเชื่อถือได้แล้ว
นิยามปัจจุบันยังเรียง date/trans_id ให้สอดคล้องกับ risk tier และ risk analytics เดิม

## 7. ข้อจำกัด snapshot และการแสดงผล KPI

Periodic account-month snapshot มีข้อมูลรายเดือน แต่ **ไม่ใช่** ประวัติ SCD2 risk tier ครบทุกเดือน
ฐาน QA มี observed risk-tier snapshot เพียงเดือน 1998-12 ครอบคลุม 4,424 จาก 4,500 บัญชี
ขาด 76 บัญชีจากประชากรเปิดบัญชี จึงใช้เป็นภาพ ณ จุดเวลาเดียว ไม่อ้างเป็น trend 72 เดือน
การ replay/backfill ต้องออกแบบและรันเรียงเดือนร่วมกับคนที่ 1/2
ไม่แทนประวัติ observed snapshots ด้วย logic ใหม่โดยไม่แจ้งเปลี่ยนนิยาม

KPI ที่ไม่ครบมี 10 แถว: R004 ทุก window/cohort 9 แถว และ R010 1 แถว
ทุกแถวให้ `metric_value=NULL` และ `data_status=partial_history`
Source thin-file counts ที่หน้าต่าง 3/6/12 เดือนคือ 1/45/254 สัญญา;
S06 ที่เป็น NULL คือ 2/0/0 สัญญาตามลำดับ จึงเปิดเผยปัญหาครอบคลุมมากกว่ารอบก่อนที่ดูเพียงค่า NULL

Metabase ต้องแสดง NULL/partial ว่า “ข้อมูลไม่พอ” ไม่ใช่ 0
ยังไม่ได้แก้ saved dashboard ใน Metabase สามารถใช้ expression SQL นี้เป็นข้อกำหนดการแสดงผล:

```sql
select metric_key, window_months, cohort, metric_value, data_status,
       case when data_status <> 'ok' then 'ข้อมูลไม่พอ'
            else metric_value::text end as display_value
from mart.mart_metrics
where metric_key in ('R004', 'R010');
```

## 8. วิธีรันและตรวจซ้ำ

ใช้ PowerShell จาก root ของโปรเจกต์ และฐาน QA ที่โหลด raw 8 ตารางไว้แล้ว
ไม่โหลด raw ใหม่หรือใช้ `docker compose down -v` ระหว่างรักษาข้อมูลทดสอบ

```powershell
docker start berka_postgres berka_airflow_scheduler
docker exec berka_postgres pg_isready -U dw_user -d credit_dw_transaction_qa
```

รัน build และ tests ด้วย dbt โดยตรง (สคริปต์ verify_role3.py ถูกลบแล้ว):

```powershell
docker exec -e DBT_DBNAME=credit_dw_transaction_qa berka_airflow_scheduler dbt build --project-dir /opt/airflow/dbt/credit_dw --profiles-dir /opt/airflow/dbt_root --select +tag:role3 --indirect-selection cautious --threads 1 --vars 'run_month: 1998-12-01' --target-path /tmp/role3_acceptance_target --log-path /tmp/role3_acceptance_logs
```

`--threads 1` ลดงานพร้อมกัน; ต้องกำหนด `DBT_DBNAME=credit_dw_transaction_qa` ตามคำสั่ง
dbt โดยตรงไม่มีเงื่อนไขปฏิเสธฐานที่ชื่อไม่ลงท้าย `_qa` แบบสคริปต์เดิม
ตรวจว่าไม่มี fail/error/skipped และอ่าน warnings ทุกข้อ ผล dbt อยู่ที่
`/tmp/role3_acceptance_target/run_results.json` ภายใน container
หากต้องตรวจจำนวนแถว, balance gaps และ snapshot coverage ให้รัน SQL ใน Appendix D เพิ่ม
คำสั่งนี้ไม่สร้างรายงานรวมรูปแบบเดิมที่มี `automated_checks_passed` หรือ `ready_for_handoff`
เก็บผลรอบใหม่โดยปรับข้อมูลและภาคผนวกของสรุปนี้ หากต้องการรักษาเอกสารคนที่ 3 ไฟล์เดียว

### เปรียบเทียบ incremental โดยไม่สร้าง baseline ทับ

baseline ธันวาคมได้จาก full-refresh ธันวาคมก่อนทดลอง; baseline ก่อนธันวาคมได้จาก
full-refresh พฤศจิกายนก่อนเพิ่มเดือน การเปรียบเทียบต้องใช้ schema/คอลัมน์ตรงกันและ
ตรวจว่า trans_id ทั้งสองฝั่ง unique/non-NULL ก่อนใช้ full join แทน EXCEPT ALL
SQL นี้เป็น read-only ต้องมีตาราง baseline เดิมใน QA:

```sql
set statement_timeout = '60s';
set work_mem = '4MB';

select count(*) as differing_rows
from core.fct_transaction f
full outer join role3_audit.tx_full_dec b using(trans_id)
where f.trans_id is null or b.trans_id is null
   or row(f.*) is distinct from row(b.*);

select count(*) as changed_historical_rows
from (select * from core.fct_transaction where trans_date<date '1998-12-01') f
full outer join role3_audit.tx_before_dec b using(trans_id)
where f.trans_id is null or b.trans_id is null
   or row(f.*) is distinct from row(b.*);
```

ต้องได้ 0 ทั้งคู่ และได้ differing_rows=0 หลังรันเดือนเดิมซ้ำด้วย
Docker เคยเกิด API 500 และ container หยุด/เริ่มกู้คืน; SQL อาจเริ่มแล้วแต่ client ไม่ได้ผล
อย่ารันซ้ำทันที ให้ตรวจ pg_isready และ pg_stat_activity ก่อน
EXCEPT ALL เคย timeout ที่ 90 วินาที ขณะที่การเทียบด้วย unique key สำเร็จ
statement_timeout คุม SQL แต่ไม่ครอบคลุม Docker API ที่ไม่ตอบสนอง

## 9. งานส่งต่อและสิ่งที่ยังไม่ยืนยัน

| ผู้รับผิดชอบร่วม | งานที่ยังต้องประสาน |
|---|---|
| คนที่ 4 | อนุมัติ input contract แล้วเปลี่ยน input_transactions/input_loans ไปอ่าน facts |
| คนที่ 2 | ทบทวนการใช้ periodic snapshot กับ risk-tier logic โดยเฉพาะเดือนว่างที่เดิมไม่มี observation |
| คนที่ 1/2 | ตัดสินใจและตรวจ replay/backfill ประวัติ snapshot หากต้องการ trend |
| คนที่ 4 | เลือก roll-up ที่ใช้ใน dashboard; ชื่อ agg_district_risk เดิมยังอยู่ในส่วน risk ไม่สร้างชื่อซ้ำ |
| คนที่ 1 | ทดสอบ full-load DAG และ Time-Machine จริง รวม fail-stop; ไม่ใช้ QA model tests อ้างว่า integration ผ่านแล้ว |
| Buddy / ทีม | รีวิว PR, ยอมรับข้อจำกัด, รายงาน/สไลด์และซ้อม demo |
| ผู้ทำ dashboard | เชื่อม facts/KPI และแสดงข้อมูลไม่พอแทน 0 สำหรับ partial/NULL |

การขยาย dim_date ที่เดิมเป็นงานส่งต่อได้ทำและตรวจแล้ว ไม่ใช่งานค้างปัจจุบัน
ไม่มีการปรับ Notion, risk scores หรือ DAG ระหว่างจัดเอกสารครั้งนี้

## 10. รายการไฟล์และหลักฐานที่รวมไว้

รายการไฟล์ปัจจุบัน ประวัติไฟล์เอกสารที่ยุบ และ SQL/JSON ต้นฉบับที่จำเป็นอยู่ในภาคผนวกถัดไป
ไฟล์ .sql models/tests, YAML และ seeds ยังคงอยู่
ยุบเอกสาร `docs/role3*` เดิม และลบสคริปต์ QA wrapper ตามการลดไฟล์เพิ่มเติม
ไม่ลบข้อมูล PostgreSQL หรือตาราง baseline


## Appendix A. Complete current file inventory

Paths are relative to the project root. New role 3 source files remain in place; the two shared dimension files are modifications, not newly created files.

### Models and model schemas: facts

- `dbt/credit_dw/models/marts/facts/fct_account_month.sql`
- `dbt/credit_dw/models/marts/facts/fct_loan_lifecycle.sql`
- `dbt/credit_dw/models/marts/facts/fct_standing_order.sql`
- `dbt/credit_dw/models/marts/facts/fct_transaction.sql`
- `dbt/credit_dw/models/marts/facts/lifecycle_schema.yml`
- `dbt/credit_dw/models/marts/facts/schema.yml`

### Models and model schemas: aggregates

- `dbt/credit_dw/models/marts/aggregates/agg_bad_rate_cube.sql`
- `dbt/credit_dw/models/marts/aggregates/agg_district_loan_rollup.sql`
- `dbt/credit_dw/models/marts/aggregates/mart_balance_quality.sql`
- `dbt/credit_dw/models/marts/aggregates/mart_metrics.sql`
- `dbt/credit_dw/models/marts/aggregates/schema.yml`

### KPI seeds and schemas

- `dbt/credit_dw/seeds/metric_definition.csv`
- `dbt/credit_dw/seeds/metric_definition.yml`

### Role 3 SQL tests

- `dbt/credit_dw/tests/assert_account_month_calendar.sql`
- `dbt/credit_dw/tests/assert_account_month_continuity.sql`
- `dbt/credit_dw/tests/assert_account_month_matches_transactions.sql`
- `dbt/credit_dw/tests/assert_aggregate_rates.sql`
- `dbt/credit_dw/tests/assert_all_czech_codes_mapped.sql`
- `dbt/credit_dw/tests/assert_balance_reconciles.sql`
- `dbt/credit_dw/tests/assert_bridge_weight_sums_to_one.sql`
- `dbt/credit_dw/tests/assert_cube_total_matches_fact.sql`
- `dbt/credit_dw/tests/assert_district_no_overlap.sql`
- `dbt/credit_dw/tests/assert_district_one_current_version.sql`
- `dbt/credit_dw/tests/assert_fct_transaction_matches_staging.sql`
- `dbt/credit_dw/tests/assert_fct_transaction_unique_trans_id.sql`
- `dbt/credit_dw/tests/assert_fct_transaction_values.sql`
- `dbt/credit_dw/tests/assert_incomplete_metrics_are_null.sql`
- `dbt/credit_dw/tests/assert_kpi_backtest_matches.sql`
- `dbt/credit_dw/tests/assert_lifecycle_consistency.sql`
- `dbt/credit_dw/tests/assert_lifecycle_payments.sql`
- `dbt/credit_dw/tests/assert_metric_coverage.sql`
- `dbt/credit_dw/tests/assert_metric_values.sql`
- `dbt/credit_dw/tests/assert_one_loan_per_account.sql`
- `dbt/credit_dw/tests/assert_raw_staging_row_counts.sql`
- `dbt/credit_dw/tests/assert_rollup_totals.sql`
- `dbt/credit_dw/tests/assert_signals_no_leakage.sql`
- `dbt/credit_dw/tests/assert_standing_order_matches_source.sql`
- `dbt/credit_dw/tests/warn_external_analytics_cutoff.sql`
- `dbt/credit_dw/tests/warn_metric_readiness.sql`

### Retired QA verification utility

`dbt/credit_dw/tests/verify_role3.py` เคยใช้สร้างรายงานรวม QA ในภาคผนวก แต่ถูกลบตามการลดไฟล์
ไม่ใช่ dependency ของ DAG หลักหรือ dbt models/tests ใช้คำสั่ง dbt และ SQL ในส่วน 8 แทน

### Existing shared files modified for maturity coverage

- `dbt/credit_dw/models/marts/dims/dim_date.sql`
- `dbt/credit_dw/models/marts/dims/schema.yml`

### Documentation consolidation inventory

`README.md` was updated to link to this summary. `docs/role3_summary.md` is the new consolidated document.

Current retained document: `docs/role3_summary.md`. The following historical files are consolidated here and removed as separate files; these names are a retirement record, not links to required files.

- `docs/role3_after_rollup_fix.json`
- `docs/role3_balance_chain_diagnostic.sql`
- `docs/role3_balance_chain_diagnostic.txt`
- `docs/role3_balance_followup.json`
- `docs/role3_balance_investigation.md`
- `docs/role3_checks.sql`
- `docs/role3_final_audit.json`
- `docs/role3_handoff.md`
- `docs/role3_kpi_fault_injection.json`
- `docs/role3_validation_status.json`

`dbt/credit_dw/models/marts/facts/README.md` was created earlier but was already absent before this consolidation. Its key transaction/snapshot definitions are preserved in sections 3 and 6. The QA wrapper was subsequently removed; the cutoff-warning test is retained.

## Appendix B. Latest full QA report (preserved JSON)

Source: final QA report generated at 2026-10-26T15:15:05.650190+00:00. The report is historical evidence, not a new database run during this documentation-only change.

```json
{
  "generated_at_utc": "2026-10-26T15:15:05.650190+00:00",
  "database": "credit_dw_transaction_qa",
  "run_month": "1998-12-01",
  "dbt_status": "completed",
  "errors": [],
  "warnings": [
    {
      "node": "test.credit_dw.assert_balance_reconciles",
      "status": "warn",
      "failures": 64297,
      "message": "Got 64297 results, configured to warn if != 0"
    },
    {
      "node": "test.credit_dw.warn_metric_readiness",
      "status": "warn",
      "failures": 10,
      "message": "Got 10 results, configured to warn if != 0"
    }
  ],
  "checks": {
    "fact_counts": [
      {
        "model": "lifecycle",
        "rows": 682,
        "unique_keys": 682
      },
      {
        "model": "standing_order",
        "rows": 6471,
        "unique_keys": 6471
      },
      {
        "model": "transaction",
        "rows": 1056320,
        "unique_keys": 1056320
      },
      {
        "model": "account_month",
        "rows": 185615,
        "unique_keys": 185615
      }
    ],
    "balance_gaps": [
      {
        "gap_band": "gap_up_to_1_czk",
        "account_months": 37733,
        "max_gap": "1.00"
      },
      {
        "gap_band": "gap_over_1_czk",
        "account_months": 26564,
        "max_gap": "112137.00"
      }
    ],
    "metric_readiness": [
      {
        "metric_key": "R004",
        "window_months": 3,
        "cohort": "all",
        "data_status": "partial_history"
      },
      {
        "metric_key": "R004",
        "window_months": 6,
        "cohort": "all",
        "data_status": "partial_history"
      },
      {
        "metric_key": "R004",
        "window_months": 12,
        "cohort": "all",
        "data_status": "partial_history"
      },
      {
        "metric_key": "R004",
        "window_months": 3,
        "cohort": "test",
        "data_status": "partial_history"
      },
      {
        "metric_key": "R004",
        "window_months": 6,
        "cohort": "test",
        "data_status": "partial_history"
      },
      {
        "metric_key": "R004",
        "window_months": 12,
        "cohort": "test",
        "data_status": "partial_history"
      },
      {
        "metric_key": "R004",
        "window_months": 3,
        "cohort": "train",
        "data_status": "partial_history"
      },
      {
        "metric_key": "R004",
        "window_months": 6,
        "cohort": "train",
        "data_status": "partial_history"
      },
      {
        "metric_key": "R004",
        "window_months": 12,
        "cohort": "train",
        "data_status": "partial_history"
      },
      {
        "metric_key": "R010",
        "window_months": 0,
        "cohort": "all",
        "data_status": "partial_history"
      }
    ],
    "snapshot_coverage": [
      {
        "earliest_month": "1998-12-01",
        "latest_change": "1998-12-01",
        "accounts": 4424
      }
    ],
    "maturity_date_coverage": [
      {
        "missing_dates": 0
      }
    ]
  },
  "requires_manual_review": [
    "Unresolved source balance ordering/precision gaps",
    "Payment-equivalent and assumed due-date definitions",
    "Dataset-final loan status versus historical status",
    "Standing orders have no effective dates",
    "Role 4 input switch and roll-up ownership",
    "Snapshot history coverage and maturity date dimension coverage"
  ],
  "dbt_exit_code": 0,
  "dbt_counts": {
    "success": 40,
    "pass": 233,
    "warn": 2,
    "fail": 0,
    "error": 0,
    "skipped": 0
  },
  "automated_checks_passed": true,
  "ready_for_handoff": false
}
```

## Appendix C. KPI fault-injection evidence

```json
{
  "test": "assert_incomplete_metrics_are_null",
  "baseline_passed": true,
  "fault_detected": true,
  "rollback_verified": true,
  "database": "credit_dw_transaction_qa"
}
```

## Appendix D. Acceptance SQL

Copy this SQL into one psql session connected to the QA database.

```sql
-- Run in credit_dw_transaction_qa after dbt build, before handoff.
-- 1) Grain and row counts.
select 'fct_transaction' as model,count(*) as rows,count(distinct trans_id) as unique_keys from core.fct_transaction
union all select 'fct_account_month',count(*),count(distinct (account_sk,month_end_date_sk)) from core.fct_account_month
union all select 'fct_loan_lifecycle',count(*),count(distinct loan_id) from core.fct_loan_lifecycle
union all select 'fct_standing_order',count(*),count(distinct order_id) from core.fct_standing_order;

-- 2) Snapshot totals, including empty months.
select sum(n_trans) as transactions,sum(inflow) as inflow,sum(outflow) as outflow,
       count(*) filter(where n_trans=0) as empty_months,
       count(*) filter(where not has_known_balance) as unknown_balance_months
from core.fct_account_month;

-- 3) Source balance gaps (not suppressed or repaired).
select gap_band,count(*) as account_months,max(abs(balance_reconciliation_difference)) as max_abs_gap
from mart.mart_balance_quality group by gap_band;

-- 4) Lifecycle schedule/date coverage and assumptions.
select count(*) as loans,
       count(*) filter(where maturity_date_sk not in(select date_sk from core.dim_date)) as missing_maturity_dates,
       count(*) filter(where payment_amount_total=0) as loans_without_observed_payments,
       count(*) filter(where payments_made<payments_expected) as fewer_equivalent_payments_than_scheduled
from core.fct_loan_lifecycle;

-- 5) Exactly one grand total; never SUM across all CUBE masks.
select grouping_mask,sum(n_loans) as loans,sum(n_bad) as bad_loans,sum(total_amount) as principal
from mart.agg_bad_rate_cube group by grouping_mask order by grouping_mask;

-- 6) Metrics: zero window means not applicable; do not mix cohorts/windows.
select metric_key,window_months,cohort,metric_value,unit,n_observations,data_status,status_basis
from mart.mart_metrics order by metric_key,window_months,cohort;

-- 7) Risk history coverage (one latest-month snapshot is not a 72-month replay).
select min(valid_from) as earliest_observed_month,max(valid_from) as latest_change_month,
       count(distinct account_id) as observed_accounts from core.dim_account_risk_tier;

-- 8) Integration differences, owned by role 4. Inventory, do not auto-edit.
select 'loan_input' as input,count(*) as loans from staging.input_loans;
select 'existing_risk_rollup' as model,grain,sum(n_loans) as loans
from mart.agg_district_risk group by grain;
```

## Appendix E. Balance-chain diagnostic SQL

Run in one QA psql session. Temporary tables last only for that session. This is a counterfactual diagnostic, not a replacement model.

```sql
-- Run in QA. Temporary tables exist only in this psql session.
\timing on
SET statement_timeout = '180s';
CREATE TEMP TABLE tx AS
SELECT account_id, trans_date, trans_id, signed_amount, balance_after,
       balance_after - signed_amount AS balance_before
FROM core.fct_transaction;
CREATE INDEX ON tx (account_id, trans_date, balance_before);
CREATE INDEX ON tx (account_id, trans_date, balance_after);
ANALYZE tx;

CREATE TEMP TABLE day_ends AS
SELECT a.account_id, a.trans_date,
  count(DISTINCT a.balance_after) FILTER (WHERE NOT EXISTS (
    SELECT 1 FROM tx o WHERE o.account_id=a.account_id AND o.trans_date=a.trans_date
      AND o.trans_id<>a.trans_id AND o.balance_before=a.balance_after)) AS n_last_vals,
  min(a.balance_after) FILTER (WHERE NOT EXISTS (
    SELECT 1 FROM tx o WHERE o.account_id=a.account_id AND o.trans_date=a.trans_date
      AND o.trans_id<>a.trans_id AND o.balance_before=a.balance_after)) AS day_closing,
  count(DISTINCT a.balance_before) FILTER (WHERE NOT EXISTS (
    SELECT 1 FROM tx o WHERE o.account_id=a.account_id AND o.trans_date=a.trans_date
      AND o.trans_id<>a.trans_id AND o.balance_after=a.balance_before)) AS n_first_vals,
  min(a.balance_before) FILTER (WHERE NOT EXISTS (
    SELECT 1 FROM tx o WHERE o.account_id=a.account_id AND o.trans_date=a.trans_date
      AND o.trans_id<>a.trans_id AND o.balance_after=a.balance_before)) AS day_opening,
  sum(signed_amount) AS net_flow
FROM tx a GROUP BY 1,2;

WITH d AS (
  SELECT *,
    CASE WHEN n_last_vals=1 THEN day_closing END AS c,
    CASE WHEN n_first_vals=1 THEN day_opening END AS o,
    lag(CASE WHEN n_last_vals=1 THEN day_closing END)
      OVER (PARTITION BY account_id ORDER BY trans_date) AS prev_c
  FROM day_ends
)
SELECT count(*) AS n_days,
  count(*) FILTER (WHERE n_last_vals=1 AND n_first_vals=1) AS days_unique_ends,
  count(*) FILTER (WHERE n_last_vals=0 OR n_first_vals=0) AS days_no_candidate,
  count(*) FILTER (WHERE n_last_vals>1 OR n_first_vals>1) AS days_multiple,
  count(*) FILTER (WHERE o IS NOT NULL AND prev_c IS NOT NULL) AS boundaries_checked,
  count(*) FILTER (WHERE o IS NOT NULL AND prev_c IS NOT NULL
    AND abs(o-prev_c)>0.005) AS boundaries_broken,
  count(*) FILTER (WHERE n_last_vals=1 AND n_first_vals=1
    AND abs(c-o-net_flow)>0.005) AS unique_ends_with_flow_gap
FROM d;

WITH d AS (
  SELECT *, lag(CASE WHEN n_last_vals=1 THEN day_closing END)
    OVER (PARTITION BY account_id ORDER BY trans_date) AS prev_c
  FROM day_ends
)
SELECT CASE WHEN abs(day_opening-prev_c)<=0.005 THEN 'within_0.005'
            WHEN abs(day_opening-prev_c)<=1 THEN 'over_0.005_up_to_1'
            ELSE 'over_1' END AS boundary_gap_band, count(*)
FROM d WHERE n_first_vals=1 AND prev_c IS NOT NULL
GROUP BY 1 ORDER BY 1;

-- Counterfactual only: compare the suggested fallback without changing facts.
WITH ranked AS (
  SELECT *, row_number() OVER (PARTITION BY account_id, trans_date
      ORDER BY (signed_amount<0), trans_id) AS rn_fwd,
    row_number() OVER (PARTITION BY account_id, trans_date
      ORDER BY (signed_amount<0) DESC, trans_id DESC) AS rn_rev
  FROM tx
), fallback AS (
  SELECT account_id, trans_date,
    max(balance_before) FILTER (WHERE rn_fwd=1) AS o,
    max(balance_after) FILTER (WHERE rn_rev=1) AS c
  FROM ranked GROUP BY 1,2
), days AS (
  SELECT e.account_id,e.trans_date,
    coalesce(CASE WHEN n_first_vals=1 THEN day_opening END,f.o) AS o,
    coalesce(CASE WHEN n_last_vals=1 THEN day_closing END,f.c) AS c,
    n_first_vals=1 AND n_last_vals=1 AS unique_ends
  FROM day_ends e JOIN fallback f USING(account_id,trans_date)
), months AS (
  SELECT account_id,date_trunc('month',trans_date)::date AS trans_month,
    (array_agg(o ORDER BY trans_date))[1] AS observed_opening,
    (array_agg(c ORDER BY trans_date DESC))[1] AS observed_closing,
    bool_and(unique_ends) AS all_days_have_unique_ends
  FROM days GROUP BY 1,2
), grouped AS (
  SELECT f.*,m.observed_opening,m.observed_closing,m.all_days_have_unique_ends,
    count(m.observed_closing) OVER (PARTITION BY f.account_id ORDER BY f.trans_month) AS balance_group
  FROM core.fct_account_month f LEFT JOIN months m USING(account_id,trans_month)
), carried AS (
  SELECT *,max(observed_closing) OVER (PARTITION BY account_id,balance_group) AS candidate_closing
  FROM grouped
), compared AS (
  SELECT *,candidate_closing-coalesce(lag(candidate_closing) OVER (
    PARTITION BY account_id ORDER BY trans_month),observed_opening)-net_flow AS candidate_difference
  FROM carried
)
SELECT count(*) AS account_months,
  count(*) FILTER(WHERE abs(balance_reconciliation_difference)>0.005) AS original_gap_rows,
  count(*) FILTER(WHERE abs(candidate_difference)>0.005) AS candidate_gap_rows,
  count(*) FILTER(WHERE abs(candidate_difference)>0.005 AND all_days_have_unique_ends) AS gaps_despite_unique_ends,
  count(*) FILTER(WHERE abs(candidate_difference)>0.005 AND NOT all_days_have_unique_ends) AS gaps_with_ambiguous_ends
FROM compared;
```

### Captured diagnostic output

```text
Timing is on.
SET
Time: 0.438 ms
SELECT 1056320
Time: 3077.407 ms (00:03.077)
CREATE INDEX
Time: 739.282 ms
CREATE INDEX
Time: 739.903 ms
ANALYZE
Time: 123.759 ms
SELECT 814768
Time: 9506.840 ms (00:09.507)
 n_days | days_unique_ends | days_no_candidate | days_multiple | boundaries_checked | boundaries_broken | unique_ends_with_flow_gap 
--------+------------------+-------------------+---------------+--------------------+-------------------+---------------------------
 814768 |           812168 |                20 |          2580 |             805126 |             44433 |                         0
(1 row)

Time: 1695.853 ms (00:01.696)
 boundary_gap_band  | count  
--------------------+--------
 over_0.005_up_to_1 |  44433
 within_0.005       | 760693
(2 rows)

Time: 1461.793 ms (00:01.462)
 account_months | original_gap_rows | candidate_gap_rows | gaps_despite_unique_ends | gaps_with_ambiguous_ends 
----------------+-------------------+--------------------+--------------------------+--------------------------
         185615 |             64297 |              45219 |                    43254 |                     1965
(1 row)

Time: 6411.801 ms (00:06.412)
```

## Appendix F. Earlier validation milestones

| Stage | Successful build nodes | Passing tests | Warning tests | Fail/Error/Skipped | Meaning |
|---|---:|---:|---:|---|---|
| Before numeric cast fix | 39 | 226 | 3 | 0/1/5 | Roll-up integer overflow; not an accepted build |
| After roll-up cast fix | 40 | 231 | 3 | 0/0/0 | Maturity dimension and incomplete KPI issues still visible |
| After date/KPI follow-up | 40 | 233 | 2 | 0/0/0 | Maturity missing references fixed; thin-file handling stricter |
| Final saved QA report | 40 | 233 | 2 | 0/0/0 | Authoritative saved final report in Appendix B |

Older static-check counts and interrupted Docker runs are historical milestones and do not override the latest report.
