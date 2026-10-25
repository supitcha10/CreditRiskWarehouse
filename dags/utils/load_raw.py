import os
import psycopg2

DB_CONFIG = {
    "dbname": os.getenv("DBT_DBNAME", "credit_dw"),
    "user": os.getenv("DBT_USER", "dw_user"),
    "password": os.getenv("DBT_PASSWORD", "dw_pass"),
    "host": os.getenv("DBT_HOST", "postgres"),
    "port": "5432"
}

RAW_DATA_PATH = "/opt/airflow/raw_data"

def get_db_connection():
    return psycopg2.connect(**DB_CONFIG)

def ensure_raw_schema(cursor):
    cursor.execute("CREATE SCHEMA IF NOT EXISTS raw;")

def load_single_csv_to_raw(file_name, table_name, batch_id="FULL_LOAD", conn=None):
    should_close_conn = False
    if conn is None:
        conn = get_db_connection()
        should_close_conn = True

    cursor = conn.cursor()
    ensure_raw_schema(cursor)

    file_path = os.path.join(RAW_DATA_PATH, file_name)

    if not os.path.exists(file_path):
        print(f"⚠️ Warning: File {file_name} not found at {file_path}")
        if should_close_conn:
            cursor.close()
            conn.close()
        return False

    with open(file_path, 'r', encoding='utf-8', errors='ignore') as f:
        first_line = f.readline().strip()
        sep = ';' if ';' in first_line else ','
        headers = [col.replace('"', '').strip().lower() for col in first_line.split(sep)]

    cols_schema = ", ".join([f'"{col}" TEXT' for col in headers])
    create_table_sql = f"""
        DROP TABLE IF EXISTS raw."{table_name}" CASCADE;
        CREATE TABLE raw."{table_name}" (
            {cols_schema},
            _batch_id VARCHAR(50),
            _source_file VARCHAR(100),
            _loaded_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        );
    """
    cursor.execute(create_table_sql)

    copy_sql = f"""
        COPY raw."{table_name}" ({', '.join([f'"{c}"' for c in headers])})
        FROM STDIN WITH (FORMAT csv, HEADER true, DELIMITER '{sep}');
    """
    with open(file_path, 'r', encoding='utf-8', errors='ignore') as f:
        cursor.copy_expert(sql=copy_sql, file=f)

    cursor.execute(
        f"UPDATE raw.\"{table_name}\" SET _batch_id = %s, _source_file = %s WHERE _batch_id IS NULL;",
        (batch_id, file_name)
    )
    conn.commit()

    cursor.close()
    if should_close_conn:
        conn.close()
    return True

def load_all_berka_raw():
    tables_map = {
        "account.csv": "account",
        "client.csv": "client",
        "disp.csv": "disp",
        "district.csv": "district",
        "card.csv": "card",
        "loan.csv": "loan",
        "order.csv": "order",
        "trans.csv": "trans"
    }

    conn = get_db_connection()
    for file_name, table_name in tables_map.items():
        load_single_csv_to_raw(
            file_name=file_name,
            table_name=table_name,
            batch_id="FULL_LOAD",
            conn=conn
        )
    conn.close()