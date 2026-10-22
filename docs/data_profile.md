# Data Profile — Berka Dataset (Kaggle: marceloventura/the-berka-dataset)

> ทำโดยคนที่ 2 (Data Prep & Dimensions) จากไฟล์จริงทั้ง 8 ไฟล์ · ตัวเลขทุกตัวในหน้านี้มาจาก query บนข้อมูลที่โหลดเข้า `raw` แล้ว

## 1. รูปแบบไฟล์

| หัวข้อ | ค่า |
|---|---|
| Delimiter | `;` |
| Quote | `"` (ข้อความมีเครื่องหมายคำพูดครอบ, ตัวเลขไม่มี) |
| Header | มีทุกไฟล์ · `district.csv` ใช้ชื่อคอลัมน์ `A1`–`A16` (ไม่มีเครื่องหมายคำพูด) |
| บรรทัดใหม่ | CRLF (Windows) |
| Encoding | ASCII |
| วันที่ | `YYMMDD` เช่น `930705` · `card.issued` มีเวลาติดมา `931107 00:00:00` |

## 2. จำนวนแถว (ตรงกับเอกสารต้นฉบับทุกไฟล์)

| ไฟล์ | แถว | ช่วงวันที่ |
|---|---:|---|
| account | 4,500 | เปิดบัญชี 1993-01-01 → 1997-12-29 |
| client | 5,369 | เกิด 1911 → 1987 |
| disp | 5,369 | — |
| card | 892 | ออกบัตร 1993-11-07 → 1998-12-29 |
| loan | 682 | อนุมัติ 1993-07-05 → 1998-12-08 |
| order | 6,471 | — |
| trans | 1,056,320 | 1993-01-01 → 1998-12-31 (ทุกบัญชีมีธุรกรรม) |
| district | 77 | สถิติปี 1995 และ 1996 |

## 3. ข้อเท็จจริงที่ยืนยันแล้ว (กระทบการออกแบบ)

- **สถานะสินเชื่อ:** A 203 · B 31 · C 403 · D 45 → สินเชื่อมีปัญหา (B+D) = **76 สัญญา**
- **1 บัญชีมีสินเชื่อได้ไม่เกิน 1 สัญญา** (ยืนยันแล้ว) → `stg_loan.account_id` unique
- **ทุกบัญชีมี OWNER 1 คนพอดี** + DISPONENT 0–1 คน (869 บัญชีมี 2 คน)
- **บัตรออกให้ OWNER เท่านั้น** และ **1 บัญชีมีบัตรไม่เกิน 1 ใบ** (junior 145 · classic 659 · gold 88) → Q4 ใช้บัตรของเจ้าของบัญชีได้ตรง ๆ · บัญชีไม่มีบัตร 3,608 บัญชี
- **duration สินเชื่อ** มี 5 ค่า: 12 / 24 / 36 / 48 / 60 เดือน (กระจายเท่า ๆ กัน 130–145 สัญญา) · วงเงิน 4,980 → 590,820 CZK
- **8 ภาค / 77 เขต:** Prague 1 · central Bohemia 12 · east Bohemia 11 · north Bohemia 10 · north Moravia 11 · south Bohemia 8 · south Moravia 14 · west Bohemia 10

## 4. ค่าที่หาย / ค่าแปลก

| จุด | สิ่งที่เจอ | จัดการยังไง |
|---|---|---|
| `district` A12, A15 | Jesenik (district 69) เป็น `?` (ว่างงาน + อาชญากรรมปี 95) | staging → NULL · `dim_district` ปี 95 ใช้ค่าปี 96 แทน + `is_imputed = true` |
| `trans.k_symbol` | ไม่มีค่าได้ 3 แบบ: `""` 481,871 · `" "` 53,433 · NULL 10 | `nullif(trim(...), '')` |
| `trans.operation` | ว่าง 183,114 แถว = ดอกเบี้ยรับ (UROK) ทั้งหมด | NULL |
| `order.k_symbol` | `" "` 1,379 แถว | NULL |
| `trans.bank/account` | ว่าง 782,812 แถว (มีค่าเฉพาะโอนข้ามธนาคาร 273,508) | NULL |

## 5. รหัสภาษาเช็กทั้งหมดที่มีจริง (→ seed `czech_code_map.csv`)

| คอลัมน์ | รหัส (จำนวนแถว) |
|---|---|
| account.frequency | POPLATEK MESICNE 4,167 · POPLATEK TYDNE 240 · POPLATEK PO OBRATU 93 |
| trans.type | VYDAJ 634,571 · PRIJEM 405,083 · VYBER 16,666 |
| trans.operation | VYBER 434,918 · PREVOD NA UCET 208,283 · (ว่าง) 183,114 · VKLAD 156,743 · PREVOD Z UCTU 65,226 · VYBER KARTOU 8,036 |
| trans.k_symbol | UROK 183,114 · SLUZBY 155,832 · SIPO 118,065 · DUCHOD 30,338 · POJISTNE 18,500 · UVER 13,580 · SANKC. UROK 1,577 |
| order.k_symbol | SIPO 3,502 · UVER 717 · POJISTNE 532 · LEASING 341 |

คู่ type × operation ที่มีจริง 7 แบบ — ค่าธรรมเนียม (SLUZBY), ดอกเบี้ยปรับ (SANKC. UROK) และจ่ายบิลบางส่วน **ถูกบันทึกเป็น operation VYBER (ถอนเงินสด)** → `dim_trans_type.is_cash_withdrawal` จึงนับเฉพาะรายการที่ไม่มี k_symbol เพื่อไม่ให้สัญญาณ S07 นับเกินจริง

## 6. ⚠️ ยอดคงเหลือ (balance) — สำคัญสำหรับคนที่ 3 และ 4

- **ในวันเดียวกัน `trans_id` ไม่ได้เรียงตามลำดับเวลา** เช่น สิ้นเดือนดอกเบี้ยรับ (UROK) ถูกบวกก่อนรายการถอนที่มี trans_id น้อยกว่า
- ดอกเบี้ยมี**เศษปัด ~0.10 CZK** → ถ้าคิดยอดสะสมจาก signed_amount ต่อกันยาว ๆ จะเพี้ยนสะสม
- ตรวจแล้ว: **ทุกธุรกรรม (1,056,320 แถว) กระทบยอดได้ภายใน ±1 CZK** เมื่อเทียบ `balance_after − signed_amount` กับยอดในวันเดียวกันหรือวันก่อนหน้า
- **ข้อแนะนำ:** ใช้ `balance_after` จากข้อมูลโดยตรง อย่าคำนวณยอดสะสมเอง
  - **ยอดต่ำสุด / ยอดติดลบ** ของเดือน: ใช้ `min(balance_after)` ได้เลย ไม่ขึ้นกับลำดับในวัน
  - **ยอดปิดของวัน** (และยอดสิ้นเดือน = ยอดปิดของวันสุดท้ายที่มีธุรกรรมในเดือน): ในวันที่มีหลายรายการ ให้เลือกค่า `balance_after` ที่ใกล้กับ (ยอดปิดวันก่อน + ผลรวม `signed_amount` ของวันนั้น) ที่สุด
- **ยอดติดลบ** 2,999 รายการ · **ดอกเบี้ยปรับ** 1,577 รายการ

<details>
<summary>SQL ที่ใช้ตรวจ balance (เอาไปทำ singular test ได้)</summary>

```sql
with t as (
    select account_id, trans_date, balance_after, balance_after - signed_amount as before
    from staging.stg_trans
),
d as (
    select account_id, trans_date, array_agg(balance_after) as bals,
           lag(array_agg(balance_after)) over (partition by account_id order by trans_date) as prev_bals
    from t group by 1, 2
)
-- แถวที่ได้ = ธุรกรรมที่กระทบยอดไม่ได้ (ต้องได้ 0 แถว)
select t.*
from t join d using (account_id, trans_date)
where not exists (select 1 from unnest(coalesce(d.prev_bals, '{}') || d.bals) b where abs(b - t.before) <= 1)
  and not (d.prev_bals is null and abs(t.before) <= 1);
```
</details>

## 7. birth_number

- รูปแบบ `YYMMDD` ผู้ชาย / `YY(MM+50)DD` ผู้หญิง · ปีเกิด 1911–1987 (ทุกค่าอยู่ใน 19xx)
- หลัง decode: ผู้ชาย 2,724 · ผู้หญิง 2,645 · ไม่มีเดือนเกิดเกิน 12
