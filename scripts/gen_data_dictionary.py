"""สร้าง docs/data_dictionary.md จากคอลัมน์จริงใน DB + description ใน schema.yml ของ dbt
ใช้: python scripts/gen_data_dictionary.py   (อ่าน DB จาก env DBT_HOST/DBT_PORT/...)"""
import os, glob, yaml, psycopg2
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
desc, col_desc = {}, {}
for f in [p for d in ("models", "seeds") for p in glob.glob(str(ROOT / "dbt/credit_dw" / d / "**/schema.yml"), recursive=True)]:
    doc = yaml.safe_load(open(f, encoding="utf-8")) or {}
    for m in doc.get("models", []) + doc.get("seeds", []):
        desc[m["name"]] = m.get("description", "")
        for c in m.get("columns", []):
            col_desc[(m["name"], c["name"])] = c.get("description", "")

conn = psycopg2.connect(host=os.getenv("DBT_HOST", "postgres"), port=int(os.getenv("DBT_PORT", "5432")),
                        user=os.getenv("DBT_USER", "dw_user"), password=os.getenv("DBT_PASSWORD", "dw_pass"),
                        dbname=os.getenv("DBT_DBNAME", "credit_dw"))
cur = conn.cursor()
out = ["# Data Dictionary — staging & core (คนที่ 2)", "",
       "> สร้างอัตโนมัติจาก `scripts/gen_data_dictionary.py` · ชนิดข้อมูลมาจาก Postgres จริง · คำอธิบายมาจาก `schema.yml`", ""]
for schema in ("staging", "core"):
    cur.execute("""select table_name, table_type from information_schema.tables
                   where table_schema=%s order by table_name""", (schema,))
    for table, ttype in cur.fetchall():
        cur.execute(f'select count(*) from "{schema}"."{table}"')
        n = cur.fetchone()[0]
        out += [f"## `{schema}.{table}`", "",
                f"{desc.get(table, '')}  ", f"*{'view' if ttype == 'VIEW' else 'table'} · {n:,} แถว*", "",
                "| คอลัมน์ | ชนิด | คำอธิบาย |", "|---|---|---|"]
        cur.execute("""select column_name, data_type from information_schema.columns
                       where table_schema=%s and table_name=%s order by ordinal_position""", (schema, table))
        for col, dtype in cur.fetchall():
            out.append(f"| `{col}` | {dtype} | {col_desc.get((table, col), '')} |")
        out.append("")
Path(ROOT / "docs/data_dictionary.md").write_text("\n".join(out), encoding="utf-8")
print("wrote docs/data_dictionary.md")
