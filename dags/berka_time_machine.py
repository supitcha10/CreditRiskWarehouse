from datetime import datetime, timedelta
from airflow import DAG
from airflow.operators.bash import BashOperator
from airflow.operators.python import ShortCircuitOperator, PythonOperator

from utils.load_raw import get_db_connection

# Time Machine: replay ทีละเดือน 1993-01 → 1998-12 (72 รอบ) เหมือนธนาคารเปิดทำการจริง
# ต้องรัน berka_full_load ก่อน 1 ครั้ง (raw + dims + facts ครบ) แล้วค่อย unpause DAG นี้
# ponytail: ใช้ BashOperator เรียก dbt ตรง ๆ ยังไม่ใช้ Cosmos DbtTaskGroup (แผน Week 11) — เปลี่ยนได้เมื่อเพิ่ม astronomer-cosmos ใน Dockerfile

DBT = 'cd /opt/airflow/dbt/credit_dw && /usr/local/bin/dbt'
PROFILES = '--profiles-dir /opt/airflow/dbt_root'
# รัน test เฉพาะที่ parent ทุกตัวถูก build ในรอบนี้ — test ข้ามโมเดล (เช่น fct_account_month vs fct_transaction)
# ใช้ run_month เป็น cutoff จึงต้องรันตอน full load ที่ทุกโมเดลอยู่เดือนเดียวกัน
CAUTIOUS = '--indirect-selection cautious'
VARS = "--vars '{run_month: \"{{ ds }}\"}'"
FIRST_MONTH = '1993-01-01'


def _drop_snapshot():
    # รอบแรกล้าง snapshot เพื่อเริ่มประวัติ SCD2 ใหม่ตั้งแต่ 1993-01 (กันแถวของ full_load ปน)
    conn = get_db_connection()
    with conn, conn.cursor() as cur:
        cur.execute('drop table if exists core.snap_account_risk_tier cascade')
    conn.close()


default_args = {
    'owner': 'data_engineer_p1',
    'retries': 1,
    'retry_delay': timedelta(minutes=1),
}

with DAG(
    dag_id='berka_time_machine',
    default_args=default_args,
    description='Monthly replay 1993-01 → 1998-12: incremental fct_transaction + risk tier snapshot (SCD2)',
    start_date=datetime(1993, 1, 1),
    end_date=datetime(1998, 12, 31),
    schedule='@monthly',
    catchup=True,          # 72 รอบ
    max_active_runs=1,     # ต้องเรียงเดือน เพราะ snapshot ต่อเนื่องกัน
    tags=['platform', 'time_machine', 'snapshot'],
) as dag:

    is_first_month = ShortCircuitOperator(
        task_id='is_first_month',
        python_callable=lambda ds: ds == FIRST_MONTH,
        op_kwargs={'ds': '{{ ds }}'},
        ignore_downstream_trigger_rules=False,
    )

    reset_snapshot = PythonOperator(
        task_id='reset_snapshot',
        python_callable=_drop_snapshot,
    )

    # เดือนนั้น: risk tier ของเดือน + โหลดธุรกรรมเดือนนั้นเข้า fct_transaction (incremental) + test
    build_month = BashOperator(
        task_id='dbt_build_month',
        bash_command=f'{DBT} build --select int_account_risk_tier fct_transaction {VARS} {CAUTIOUS} {PROFILES}',
        trigger_rule='none_failed',
    )

    snapshot = BashOperator(
        task_id='dbt_snapshot_risk_tier',
        bash_command=f'{DBT} snapshot --select snap_account_risk_tier {VARS} {PROFILES}',
    )

    # ประวัติ tier แบบอ่านง่าย + KPI ณ เดือนนั้น (dashboard โตตามเวลา) — test พัง = DAG หยุด
    publish = BashOperator(
        task_id='dbt_build_tier_history_and_kpi',
        bash_command=f'{DBT} build --select dim_account_risk_tier mart_metrics {VARS} {CAUTIOUS} {PROFILES}',
    )

    is_first_month >> reset_snapshot >> build_month
    build_month >> snapshot >> publish
