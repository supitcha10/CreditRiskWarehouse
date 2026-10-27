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

### 3.1 Complete Run (from zero to all marts + risk tier history)

Run the two DAGs **in this order, one at a time**:

| Step | DAG | What it does | Time |
| :--- | :--- | :--- | :--- |
| 1 | `berka_full_load` | Loads the 8 CSVs into `raw`, then `dbt build` (seeds, staging, core, risk analytics, marts, tests) | ~3–5 min |
| 2 | `berka_time_machine` | Replays 72 months (1993-01 → 1998-12): incremental `fct_transaction`, SCD2 snapshot of account risk tier, `dim_account_risk_tier`, `mart_metrics` | ~30–35 min |

1. `berka_full_load`: unpause → **Trigger DAG** → wait until the run is **success**. Two `WARN` tests (`assert_balance_reconciles`, `warn_metric_readiness`) are expected (see [Role 3 summary](docs/role3_summary.md)).
2. `berka_time_machine`: just **unpause** it (do not click Trigger). `catchup=True` creates all 72 monthly runs automatically and runs them one by one (`max_active_runs=1`).
   - The first month (1993-01) drops the old snapshot; later months show `reset_snapshot` as **skipped** — that is expected.
   - A month is OK when `dbt_build_month`, `dbt_snapshot_risk_tier` and `dbt_build_tier_history_and_kpi` are all green.

> ⚠️ **Do not trigger `berka_full_load` while `berka_time_machine` is still running.** `full_load` runs the snapshot with the default `run_month` (1998-12) and inserts 1998-12 versions in the middle of the replay. The last month then fails with `unique_dim_account_risk_tier_account_risk_tier_sk` (duplicate keys). Fix: replay the Time Machine from scratch (below).
>
> Also do not use **Trigger DAG** on `berka_time_machine`: a manual run uses today's date as `run_month`.

**Replay the Time Machine from scratch** (clears its run history; month 1993-01 resets the snapshot):

```bash
docker exec berka_airflow_scheduler bash -c "airflow dags delete berka_time_machine -y; airflow dags reserialize; airflow dags unpause berka_time_machine"
```

**Check the result** after all 72 runs are green:

```bash
docker compose exec postgres psql -U dw_user -d credit_dw -c "
SELECT count(*) AS versions, count(DISTINCT account_id) AS accounts FROM core.snap_account_risk_tier;
" -c "
SELECT data_status, count(*) FROM mart.mart_metrics GROUP BY 1;
"
```

Expected: 8,536 versions for 4,500 accounts, and every `mart_metrics` row `ok`.

**Reading a failed task's log:** in the Grid view click the red **square** of the task (not the bar above it) → **Logs** tab → scroll to the bottom for `ERROR` and `Done. PASS=… ERROR=…`. Files are also in `logs/dag_id=<dag>/run_id=<run>/task_id=<task>/attempt=<n>.log`.

**Start over completely** (wipes the database volume):

```bash
docker compose down -v
```

Then `docker compose up -d --build` and repeat steps 1–2.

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
3. Explore `staging`, `core` and `mart` schemas to build interactive credit risk and customer dashboards.

**pgAdmin** (optional SQL browser): **`http://localhost:5050`**, login `dw_user@mail.com` / `dw_pass`. Register a server with host `postgres`, port `5432`, user `dw_user` / `dw_pass`.

---

## 🛠️ Technical Notes

- **Rerun idempotency**: `load_raw.py` issues `DROP TABLE IF EXISTS ... CASCADE` before each reload, so reruns don't fail on dependent dbt views.
- **Raw contract** (shared with dbt): tables `raw.account`, `raw.client`, ..., `raw."order"`; all columns `text`, lowercase header names (`a1`–`a16` for district), plus `_batch_id`, `_source_file`, `_loaded_at`.
- **Defaults**: DB `credit_dw`, user `dw_user` / `dw_pass` (same as `dbt_root/profiles.yml`). Airflow metadata lives in a separate `airflow` database on the same server.
- **raw_data/** CSVs are not committed (download from Kaggle); `target/`, `logs/`, `__pycache__/` are git-ignored.
- **Role 3 facts, KPI, tests and limitations**: see [Role 3 summary](docs/role3_summary.md) for the file inventory, validation results, balance/snapshot limitations and reproducible checks.
