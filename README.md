# 🏦 Berka Credit Risk Data Warehouse Platform

An end-to-end Data Platform & ETL Infrastructure designed for the Berka Banking Dataset. Built with Docker, Apache Airflow, PostgreSQL, dbt Core, and Metabase to support credit risk modeling, business intelligence, and transactional analytics.

---

## 🏗️ System Architecture & Stack

```
                                  [ Berka Raw CSV Files ]
                                             │
                                             ▼
                              ┌──────────────────────────────┐
                              │     Python Raw Loader        │
                              │ (Idempotent DROP CASCADE)    │
                              └──────────────┬───────────────┘
                                             │
                                             ▼
                              ┌──────────────────────────────┐
                              │  PostgreSQL 16 (raw schema)  │
                              └──────────────┬───────────────┘
                                             │
                                             ▼
┌──────────────────┐          ┌──────────────────────────────┐          ┌──────────────────┐
│  Apache Airflow  ├─────────►│     dbt Transformation       ├─────────►│   Metabase BI    │
│    (2.10.2)      │ Orchestr │ (Staging, Core Star-Schema)  │ BI View  │   (Port 3000)    │
└──────────────────┘          └──────────────┬───────────────┘          └──────────────────┘
                                             │
                                             ▼
                              ┌──────────────────────────────┐
                              │       dbt Docs / Lineage     │
                              │      (Catalog & DAG)         │
                              └──────────────────────────────┘
```

### Tech Stack
- **Orchestration**: Apache Airflow `2.10.2`
- **Database Engine**: PostgreSQL `16` (`credit_dw`)
- **Transformation Layer**: dbt Core `1.12.6` with `dbt-postgres` `1.11.0` (pinned in `Dockerfile`, isolated venv)
- **Business Intelligence**: Metabase `v0.4x/3000`
- **Containerization**: Docker & Docker Compose

---

## 📊 Data Verification & Pipeline Metrics

The pipeline automatically processes 8 core banking tables. Upon running `berka_full_load`, the following core dimension and staging tables are populated and validated:

| Schema & Table | Record Count | Description |
| :--- | :--- | :--- |
| `staging.stg_trans` | **1,056,320** | Cleaned and parsed historical transactions |
| `core.dim_client` | **5,369** | Demographic & client demographic profiles |
| `core.dim_account` | **4,500** | Account-level attributes and frequencies |
| `core.dim_card` | **893** | Issued credit card details |

---

## 🚀 Getting Started & Usage Guide

### 1. Prerequisites
- [Docker Desktop](https://www.docker.com/products/docker-desktop/) installed and running
- Git
- Python 3.9+ (for running local dbt docs server)

---

### 2. Infrastructure Launch
Clone the repository and bring up the containerized environment:

```bash
# Clone the repository
git clone https://github.com/noranora-88/CreditRiskWarehouse.git
cd CreditRiskWarehouse

# Put the 8 Berka CSVs (account, card, client, disp, district, loan, order, trans) into raw_data/

# Build the Airflow image (with dbt) and spin up all services (Postgres, Airflow, Metabase)
docker compose up -d --build
```

Verify that all containers are healthy (`docker compose ps`).

> **Upgrading from an older checkout?** The Airflow metadata DB moved from `credit_dw` to its own `airflow` database, which Postgres only creates on a fresh volume. Run `docker compose down -v` once (this wipes the Postgres volume; just re-run `berka_full_load` afterwards), then `docker compose up -d --build`.

---

### 3. Running the Data Pipeline (Airflow)
1. Access Airflow UI at **`http://localhost:8080`**
2. Credentials:
   - **Username**: `airflow`
   - **Password**: `airflow`
3. Locate the DAG named **`berka_full_load`**.
4. Unpause the DAG and click **Trigger DAG** to run full ingestion, transformation, and DQ tests.

---

### 4. Database Verification
To inspect record counts and data integrity via SQL:

```bash
docker compose exec postgres psql -U dw_user -d credit_dw -c "
SELECT 'staging.stg_trans' as table_name, COUNT(*) FROM staging.stg_trans
UNION ALL
SELECT 'core.dim_account', COUNT(*) FROM core.dim_account
UNION ALL
SELECT 'core.dim_client', COUNT(*) FROM core.dim_client
UNION ALL
SELECT 'core.dim_card', COUNT(*) FROM core.dim_card;
"
```

---

### 5. Data Governance & Lineage (dbt Docs)
Generate and inspect data dictionary and dependency lineage graphs:

1. **Generate Documentation Catalog** (inside container):
   ```bash
   docker compose exec airflow-webserver dbt docs generate --project-dir /opt/airflow/dbt/credit_dw --profiles-dir /opt/airflow/dbt_root
   ```

2. **Host Local Web Server** (from your Host Machine terminal):
   ```powershell
   cd dbt/credit_dw/target
   python -m http.server 8081
   ```

3. Open your browser and navigate to: **`http://localhost:8081`**

---

### 6. Business Intelligence Setup (Metabase)
1. Open Metabase UI at **`http://localhost:3000`**
2. Connect to the database using these settings:
   - **Database Type**: PostgreSQL
   - **Host**: `postgres` (or `localhost` if connecting externally)
   - **Port**: `5432`
   - **Database Name**: `credit_dw`
   - **Username**: `dw_user`
   - **Password**: `dw_pass`
3. Explore `staging` and `core` schemas to build interactive credit risk and customer dashboards.

---

## 🛠️ Technical Notes

- **Rerun idempotency**: `load_raw.py` issues `DROP TABLE IF EXISTS ... CASCADE` before each reload, so reruns don't fail on dependent dbt views.
- **Raw contract** (shared with dbt): tables `raw.account`, `raw.client`, ..., `raw."order"`; all columns `text`, lowercase header names (`a1`–`a16` for district), plus `_batch_id`, `_source_file`, `_loaded_at`.
- **Defaults**: DB `credit_dw`, user `dw_user` / `dw_pass` (same as `dbt_root/profiles.yml`). Airflow metadata lives in a separate `airflow` database on the same server.
- **raw_data/** CSVs are not committed (download from Kaggle); `target/`, `logs/`, `__pycache__/` are git-ignored.
- **Role 3 facts, KPI, tests and limitations**: see [Role 3 summary](docs/role3_summary.md) for the file inventory, validation results, balance/snapshot limitations and reproducible checks.
