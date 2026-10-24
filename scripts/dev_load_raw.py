"""
DEV ONLY — โหลด Berka CSV 8 ไฟล์เข้า schema raw เพื่อให้คนที่ 2–4 เริ่มเขียน dbt ได้ก่อน loader จริงของคนที่ 1 เสร็จ
สัญญา (contract) ของตาราง raw ที่ dbt อ้างถึง:
  - ชื่อตาราง = ชื่อไฟล์ (raw.account, raw.trans, raw."order", ...)
  - ชื่อคอลัมน์ = header ของไฟล์ (lowercase) ทุกคอลัมน์เป็น text — ไม่แปลงอะไรเลย
  - + audit columns: _batch_id, _source_file, _loaded_at
ใช้:  python scripts/dev_load_raw.py raw_data/      (อ่าน DB จาก env DBT_HOST/DBT_PORT/DBT_USER/DBT_PASSWORD/DBT_DBNAME)
"""
import csv, io, os, sys
from pathlib import Path
import psycopg2

TABLES = ["account", "client", "disp", "card", "loan", "order", "trans", "district"]

def main(data_dir: str, batch_id: str = "full_load"):
    conn = psycopg2.connect(
        host=os.getenv("DBT_HOST", "postgres"), port=int(os.getenv("DBT_PORT", "5432")),
        user=os.getenv("DBT_USER", "dw_user"), password=os.getenv("DBT_PASSWORD", "dw_pass"),
        dbname=os.getenv("DBT_DBNAME", "credit_dw"),
    )
    cur = conn.cursor()
    cur.execute("create schema if not exists raw")
    for t in TABLES:
        path = Path(data_dir) / f"{t}.csv"
        with open(path, newline="", encoding="utf-8") as f:
            header = next(csv.reader(f, delimiter=";"))
            cols = [h.strip().lower() for h in header]
            cur.execute(f'drop table if exists raw."{t}"')
            col_ddl = ", ".join(f'"{c}" text' for c in cols)
            cur.execute(f'create table raw."{t}" ({col_ddl}, _batch_id text, _source_file text, '
                        f'_loaded_at timestamptz default now())')
            col_list = ", ".join(f'"{c}"' for c in cols)
            cur.copy_expert(
                f'copy raw."{t}" ({col_list}) from stdin with (format csv, delimiter \';\', quote \'"\')', f)
        cur.execute(f'update raw."{t}" set _batch_id = %s, _source_file = %s', (batch_id, path.name))
        cur.execute(f'select count(*) from raw."{t}"')
        print(f"raw.{t:<9} {cur.fetchone()[0]:>9,} rows")
    conn.commit()
    conn.close()

if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "raw_data")
