# Data Dictionary — staging & core (คนที่ 2)

> สร้างอัตโนมัติจาก `scripts/gen_data_dictionary.py` · ชนิดข้อมูลมาจาก Postgres จริง · คำอธิบายมาจาก `schema.yml`

## `staging.czech_code_map`

ตารางแปลรหัสภาษาเช็ก → อังกฤษ/ไทย สร้างจากรหัสที่มีจริงในข้อมูล (ดู docs/data_profile.md) + flag ที่สัญญาณใช้  
*table · 19 แถว*

| คอลัมน์ | ชนิด | คำอธิบาย |
|---|---|---|
| `column_name` | text | คอลัมน์ต้นทาง: frequency / type / operation / k_symbol |
| `code` | text | รหัสภาษาเช็กตามไฟล์ |
| `label_en` | text |  |
| `label_th` | text |  |
| `is_income` | boolean | type = PRIJEM (เงินเข้า) |
| `is_cash_withdrawal` | boolean | type/operation ที่เป็นการถอนเงินสด |
| `is_penalty` | boolean | SANKC. UROK — ดอกเบี้ยปรับเพราะยอดติดลบ |
| `is_loan_payment` | boolean | UVER — ผ่อนสินเชื่อ |

## `staging.int_account_risk_tier`

risk tier ของแต่ละบัญชี ณ เดือน var('run_month') ตามกฎของคนที่ 4 (Notion: Risk Tier) · ป้อนให้ snap_account_risk_tier  
*view · 4,424 แถว*

| คอลัมน์ | ชนิด | คำอธิบาย |
|---|---|---|
| `account_id` | integer |  |
| `as_of_month` | date | เดือนที่ประเมิน (= run_month) |
| `risk_tier` | text | Red = ยอดติดลบหรือดอกเบี้ยปรับ · Amber = เคยแดงใน 2 เดือนก่อน / ยอดต่ำสุด < 5,000 / ยอดลดติดกัน 2 เดือนและต่ำสุด < 10,000 · Green = อื่น ๆ |
| `tier_reason` | text |  |
| `min_balance` | numeric | ยอดต่ำสุดของเดือน |
| `closing_balance` | numeric | ยอดสิ้นเดือน = balance ของรายการสุดท้าย (วันล่าสุด แล้ว trans_id มากสุด) |

## `staging.stg_account`

บัญชี — 1 แถวต่อ 1 บัญชี (4,500)  
*view · 4,500 แถว*

| คอลัมน์ | ชนิด | คำอธิบาย |
|---|---|---|
| `account_id` | integer |  |
| `district_id` | integer |  |
| `frequency_code` | text |  |
| `statement_frequency` | text | frequency ที่แปลเป็นอังกฤษแล้ว |
| `open_date` | date |  |

## `staging.stg_card`

บัตร — 892 ใบ · ออกให้ OWNER เท่านั้น · 1 บัญชีมีบัตรได้ไม่เกิน 1 ใบ  
*view · 892 แถว*

| คอลัมน์ | ชนิด | คำอธิบาย |
|---|---|---|
| `card_id` | integer |  |
| `disp_id` | integer |  |
| `card_type` | text |  |
| `issued_date` | date |  |

## `staging.stg_client`

ลูกค้า — 1 แถวต่อ 1 คน (5,369) · gender/birth_date decode จาก birth_number  
*view · 5,369 แถว*

| คอลัมน์ | ชนิด | คำอธิบาย |
|---|---|---|
| `client_id` | integer |  |
| `birth_number` | text |  |
| `gender` | text |  |
| `birth_date` | date |  |
| `district_id` | integer |  |

## `staging.stg_disp`

สิทธิ์ลูกค้าบนบัญชี — ทุกบัญชีมี OWNER 1 คน และ DISPONENT ได้อีก 0–1 คน  
*view · 5,369 แถว*

| คอลัมน์ | ชนิด | คำอธิบาย |
|---|---|---|
| `disp_id` | integer |  |
| `client_id` | integer |  |
| `account_id` | integer |  |
| `disp_type` | text |  |

## `staging.stg_district`

ข้อมูลเขต 77 แห่ง · Jesenik (69) ไม่มีข้อมูลว่างงาน/อาชญากรรมปี 95 ('?' → NULL)  
*view · 77 แถว*

| คอลัมน์ | ชนิด | คำอธิบาย |
|---|---|---|
| `district_id` | integer |  |
| `district_name` | text |  |
| `region_name` | text |  |
| `inhabitants` | integer |  |
| `n_municipalities_lt_500` | integer |  |
| `n_municipalities_500_1999` | integer |  |
| `n_municipalities_2000_9999` | integer |  |
| `n_municipalities_ge_10000` | integer |  |
| `n_cities` | integer |  |
| `urban_ratio` | numeric |  |
| `avg_salary` | integer |  |
| `unemployment_95` | numeric |  |
| `unemployment_96` | numeric |  |
| `entrepreneurs_per_1000` | integer |  |
| `crimes_95` | integer |  |
| `crimes_96` | integer |  |

## `staging.stg_loan`

สินเชื่อ — 682 สัญญา · 1 บัญชีมีได้ไม่เกิน 1 สัญญา  
*view · 682 แถว*

| คอลัมน์ | ชนิด | คำอธิบาย |
|---|---|---|
| `loan_id` | integer |  |
| `account_id` | integer |  |
| `loan_date` | date |  |
| `amount` | numeric |  |
| `duration_months` | integer |  |
| `monthly_payment` | numeric |  |
| `status` | text |  |
| `status_desc` | text |  |
| `is_bad` | boolean |  |
| `is_running` | boolean |  |

## `staging.stg_order`

คำสั่งโอนเงินประจำ — 6,471 รายการ  
*view · 6,471 แถว*

| คอลัมน์ | ชนิด | คำอธิบาย |
|---|---|---|
| `order_id` | integer |  |
| `account_id` | integer |  |
| `bank_to` | text |  |
| `account_to` | text |  |
| `amount` | numeric |  |
| `k_symbol_code` | text |  |
| `k_symbol` | text | ต้องแปลได้ทุกแถวที่มีรหัส |

## `staging.stg_trans`

ธุรกรรม — 1,056,320 รายการ · signed_amount = เงินเข้า + / เงินออก −  
*table · 1,056,320 แถว*

| คอลัมน์ | ชนิด | คำอธิบาย |
|---|---|---|
| `trans_id` | integer |  |
| `account_id` | integer |  |
| `trans_date` | date |  |
| `trans_month` | date |  |
| `type_code` | text |  |
| `trans_type` | text |  |
| `operation_code` | text |  |
| `operation` | text |  |
| `k_symbol_code` | text |  |
| `k_symbol` | text |  |
| `amount` | numeric |  |
| `signed_amount` | numeric |  |
| `balance_after` | numeric |  |
| `partner_bank` | text |  |
| `partner_account` | text |  |

## `core.bridge_account_client`

M:N บัญชี ↔ ลูกค้า (5,369 แถว) · weight รวมต่อบัญชี = 1  
*table · 5,369 แถว*

| คอลัมน์ | ชนิด | คำอธิบาย |
|---|---|---|
| `account_sk` | text |  |
| `client_sk` | text |  |
| `disp_id` | integer |  |
| `role` | text |  |
| `is_owner` | boolean |  |
| `weight` | numeric |  |

## `core.dim_account`

4,500 บัญชี  
*table · 4,500 แถว*

| คอลัมน์ | ชนิด | คำอธิบาย |
|---|---|---|
| `account_sk` | text |  |
| `account_id` | integer |  |
| `district_id` | integer |  |
| `frequency_code` | text |  |
| `statement_frequency` | text |  |
| `open_date` | date |  |
| `open_date_sk` | integer |  |

## `core.dim_account_risk_tier`

ประวัติ risk tier รายบัญชี (SCD2) — valid_from/valid_to เป็นเดือนของข้อมูล ไม่ใช่เวลาที่รัน dbt  
*table · 4,424 แถว*

| คอลัมน์ | ชนิด | คำอธิบาย |
|---|---|---|
| `account_risk_tier_sk` | text |  |
| `account_sk` | text |  |
| `account_id` | integer |  |
| `risk_tier` | text |  |
| `tier_reason` | text |  |
| `valid_from` | date |  |
| `valid_to` | date |  |
| `is_current` | boolean |  |

## `core.dim_card`

892 บัตร + 1 แถว 'none' (ไม่มีบัตร)  
*table · 893 แถว*

| คอลัมน์ | ชนิด | คำอธิบาย |
|---|---|---|
| `card_sk` | text |  |
| `card_id` | integer |  |
| `disp_id` | integer |  |
| `account_sk` | text |  |
| `client_sk` | text |  |
| `card_type` | text |  |
| `issued_date` | date |  |
| `issued_date_sk` | integer |  |

## `core.dim_client`

5,369 ลูกค้า  
*table · 5,369 แถว*

| คอลัมน์ | ชนิด | คำอธิบาย |
|---|---|---|
| `client_sk` | text |  |
| `client_id` | integer |  |
| `gender` | text |  |
| `birth_date` | date |  |
| `birth_year` | smallint |  |
| `age_band` | text |  |
| `home_district_id` | integer |  |

## `core.dim_date`

1 แถวต่อวัน 1993-01-01 → 1998-12-31 (2,191 แถว) · role-playing  
*table · 2,191 แถว*

| คอลัมน์ | ชนิด | คำอธิบาย |
|---|---|---|
| `date_sk` | integer | YYYYMMDD (int) |
| `full_date` | date |  |
| `year` | smallint |  |
| `quarter` | smallint |  |
| `month` | smallint |  |
| `year_month` | text |  |
| `month_start` | date |  |
| `month_name` | text |  |
| `day_of_week` | smallint |  |
| `is_weekend` | boolean |  |
| `is_month_end` | boolean |  |

## `core.dim_district`

77 เขต × 2 เวอร์ชัน (สถิติปี 95 / 96) = 154 แถว · SCD2 · join แบบ point-in-time ด้วย district_id + วันที่ของเหตุการณ์  
*table · 154 แถว*

| คอลัมน์ | ชนิด | คำอธิบาย |
|---|---|---|
| `district_sk` | text |  |
| `district_id` | integer | durable key — ไม่ unique (มี 2 เวอร์ชัน) |
| `region_sk` | text |  |
| `district_name` | text |  |
| `region_name` | text |  |
| `inhabitants` | integer |  |
| `n_cities` | integer |  |
| `urban_ratio` | numeric |  |
| `avg_salary` | integer |  |
| `entrepreneurs_per_1000` | integer |  |
| `stat_year` | smallint |  |
| `unemployment_rate` | numeric |  |
| `crimes` | integer |  |
| `crimes_per_1000` | numeric |  |
| `is_imputed` | boolean | true = ค่าปี 95 หายในต้นทาง (Jesenik) จึงใช้ค่าปี 96 แทน |
| `valid_from` | date |  |
| `valid_to` | date |  |
| `is_current` | boolean |  |

## `core.dim_region`

8 ภาค — ระดับบนของ hierarchy  
*table · 8 แถว*

| คอลัมน์ | ชนิด | คำอธิบาย |
|---|---|---|
| `region_sk` | text |  |
| `region_name` | text |  |

## `core.dim_trans_type`

Junk dimension: type × operation × k_symbol ที่มีจริง พร้อม flag สำหรับสัญญาณ  
*table · 16 แถว*

| คอลัมน์ | ชนิด | คำอธิบาย |
|---|---|---|
| `trans_type_sk` | text |  |
| `type_code` | text |  |
| `operation_code` | text |  |
| `k_symbol_code` | text |  |
| `trans_type` | text |  |
| `operation` | text |  |
| `k_symbol` | text |  |
| `description` | text |  |
| `is_income` | boolean |  |
| `is_bank_interest` | boolean |  |
| `is_cash_withdrawal` | boolean |  |
| `is_penalty` | boolean |  |
| `is_loan_payment` | boolean |  |

## `core.snap_account_risk_tier`

  
*table · 4,424 แถว*

| คอลัมน์ | ชนิด | คำอธิบาย |
|---|---|---|
| `account_id` | integer |  |
| `as_of_month` | date |  |
| `risk_tier` | text |  |
| `tier_reason` | text |  |
| `min_balance` | numeric |  |
| `closing_balance` | numeric |  |
| `dbt_scd_id` | text |  |
| `dbt_updated_at` | timestamp without time zone |  |
| `dbt_valid_from` | timestamp without time zone |  |
| `dbt_valid_to` | timestamp without time zone |  |
