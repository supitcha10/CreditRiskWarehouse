FROM apache/airflow:2.10.2-python3.11

USER root
RUN apt-get update && \
    apt-get install -y git && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/*

# dbt อยู่ใน venv แยก — dbt ใช้ protobuf 6 ซึ่งชนกับ Google provider ของ Airflow
# pin เวอร์ชันไว้ ไม่งั้น pip จะดึง dbt-core รุ่น beta มา
RUN python -m venv /opt/dbt-venv && \
    /opt/dbt-venv/bin/pip install --no-cache-dir dbt-core==1.12.6 dbt-postgres==1.11.0 && \
    ln -s /opt/dbt-venv/bin/dbt /usr/local/bin/dbt

USER airflow
