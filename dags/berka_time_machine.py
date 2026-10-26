from datetime import datetime, timedelta
from airflow import DAG
from airflow.operators.bash import BashOperator

default_args = {
    'owner': 'data_engineer_p1',
    'retries': 1,
    'retry_delay': timedelta(minutes=1),
}

with DAG(
    dag_id='berka_time_machine',
    default_args=default_args,
    description='Time Machine DAG for dbt snapshots & incremental facts',
    start_date=datetime(2024, 1, 1),
    schedule=None,
    catchup=False,
    tags=['platform', 'time_machine', 'snapshot']
) as dag:

    # เรียกใช้ /usr/local/bin/dbt โดยตรงตาม path ใน Dockerfile
    task_dbt_snapshot_build = BashOperator(
        task_id='dbt_snapshot_build',
        bash_command='cd /opt/airflow/dbt/credit_dw && /usr/local/bin/dbt snapshot --profiles-dir /opt/airflow/dbt_root && /usr/local/bin/dbt build --select marts.facts.snapshot+ --profiles-dir /opt/airflow/dbt_root'
    )

    task_dbt_snapshot_build