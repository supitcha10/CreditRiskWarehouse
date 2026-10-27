from datetime import datetime, timedelta
from airflow import DAG
from airflow.operators.python import PythonOperator
from airflow.operators.bash import BashOperator

from utils.load_raw import load_all_berka_raw

default_args = {
    'owner': 'data_engineer_p1',
    'retries': 1,
    'retry_delay': timedelta(minutes=1),
}

with DAG(
    dag_id='berka_full_load',
    default_args=default_args,
    description='Full Ingestion of 8 Berka CSV files into raw schema & trigger dbt build',
    start_date=datetime(2024, 1, 1),
    schedule=None,
    catchup=False,
    tags=['platform', 'raw_ingestion']
) as dag:

    task_load_raw = PythonOperator(
        task_id='load_raw_via_copy',
        python_callable=load_all_berka_raw
    )

    # เรียกใช้ /usr/local/bin/dbt โดยตรงตามที่สร้างไว้ใน Dockerfile
    task_dbt_build = BashOperator(
        task_id='dbt_build_all',
        bash_command='cd /opt/airflow/dbt/credit_dw && /usr/local/bin/dbt build --profiles-dir /opt/airflow/dbt_root'
    )

    task_load_raw >> task_dbt_build