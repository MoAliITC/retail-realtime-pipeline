# Retail Real-Time Analytics Pipeline

A production-grade, end-to-end data pipeline using **Snowflake Streams + Tasks + Dynamic Tables**, **dbt (incremental models)**, **Apache Airflow**, and **Jenkins CI/CD**.

---

## 🏗 Architecture

```
┌────────────────────────────────────────────────────────────────────────┐
│                        FULL PIPELINE FLOW                              │
│                                                                        │
│  Python Generator                                                      │
│  (1 event/sec)                                                         │
│       │                                                                │
│       ▼ INSERT                                                         │
│  ┌─────────────────────────────────────────────────────────────────┐  │
│  │                      SNOWFLAKE                                  │  │
│  │                                                                 │  │
│  │  RAW schema (landing zone)                                      │  │
│  │  ├── RAW.CUSTOMERS  ──► Stream ──► Task (1 min) ──► STAGING    │  │
│  │  ├── RAW.PRODUCTS   ──► Stream ──► Task (1 min) ──► STAGING    │  │
│  │  └── RAW.ORDERS     ──► Stream ──► Task (1 min) ──► STAGING    │  │
│  │                                        │                       │  │
│  │  STAGING schema (clean, typed)         │                       │  │
│  │  ├── STAGING.CUSTOMERS  ◄──────────────┘                       │  │
│  │  ├── STAGING.PRODUCTS                                          │  │
│  │  └── STAGING.ORDERS                                            │  │
│  │           │                                                    │  │
│  │           ▼ dbt run (every hour via Airflow)                   │  │
│  │  MARTS schema (star schema)                                    │  │
│  │  ├── dim_customer                                              │  │
│  │  ├── dim_product                                               │  │
│  │  ├── dim_date                                                  │  │
│  │  └── fct_orders  (INCREMENTAL - only processes new rows)       │  │
│  │                                                                │  │
│  │  ANALYTICS schema (real-time aggregations)                     │  │
│  │  ├── DT_REVENUE_BY_HOUR   (Dynamic Table, lag 1 min)          │  │
│  │  ├── DT_TOP_PRODUCTS      (Dynamic Table, lag 1 min)          │  │
│  │  └── DT_CUSTOMER_SPEND    (Dynamic Table, lag 5 min)          │  │
│  └─────────────────────────────────────────────────────────────────┘  │
│                                                                        │
│  Airflow (every hour)                                                  │
│  └── check_new_data ──► dbt_run_staging ──► dbt_run_marts             │
│                     └──► dbt_test ──► notify                          │
│                                                                        │
│  Jenkins (on git push)                                                 │
│  └── PR branch → dbt build (CI schema) → must pass before merge       │
│  └── main merge → dbt run + test (PROD schema)                        │
└────────────────────────────────────────────────────────────────────────┘
```

---

## 📐 Key Concepts Used

| Concept | Where | Why |
|---|---|---|
| Snowflake Streams | RAW tables | CDC — captures every INSERT/UPDATE/DELETE |
| Snowflake Tasks | RAW→STAGING | Micro-batch: process streams every 1 min |
| Dynamic Tables | ANALYTICS schema | Real-time aggregations, auto-refreshing |
| dbt Incremental | `fct_orders` | Only process NEW orders each run |
| dbt Full Refresh | `dim_*` tables | Dimensions rebuild fully each run |
| Airflow Sensor | DAG | Only triggers dbt if new data exists |
| Jenkins Multibranch | CI/CD | PR = test in CI schema; main = deploy PROD |

---

## 📁 Project Layout

```
retail-realtime-pipeline/
├── README.md
├── .gitignore
│
├── data_generator/           # Day 1 (Part 2): Python real-time event simulator
│   ├── requirements.txt
│   ├── .env.example
│   ├── config.py
│   └── generator.py
│
├── snowflake/                # Day 1 (Part 1): All Snowflake SQL
│   ├── 01_setup.sql          # Warehouse, DB, schemas, roles
│   ├── 02_raw_tables.sql     # Landing zone tables
│   ├── 03_streams.sql        # CDC Streams on raw tables
│   ├── 04_tasks.sql          # Tasks to process streams → staging
│   ├── 05_staging_tables.sql # Staging layer tables
│   ├── 06_dynamic_tables.sql # Real-time aggregation Dynamic Tables
│   └── 07_monitoring.sql     # Queries to monitor the live pipeline
│
├── dbt_retail/               # Days 2 & 3: dbt project
│   ├── dbt_project.yml
│   ├── packages.yml
│   ├── profiles.yml.example
│   ├── macros/
│   │   └── generate_schema_name.sql
│   └── models/
│       ├── sources.yml        # Points to STAGING schema
│       ├── staging/           # Views (light transforms)
│       └── marts/             # Tables + incremental (star schema)
│
├── airflow/                  # Day 4: Orchestration
│   ├── docker-compose.yaml
│   └── dags/
│       └── retail_realtime_dag.py
│
└── ci_cd/                    # Day 5: Jenkins + GitHub Actions
    ├── Jenkinsfile
    ├── .github/
    │   └── workflows/
    │       └── dbt_ci.yml
    └── SETUP.md
```

---

## 🚀 Setup — Run This in Order

### 0. Prerequisites
```bash
# On your laptop (install all once):
pip install snowflake-connector-python faker python-dotenv
pip install dbt-snowflake==1.7.*
pip install apache-airflow==2.8.*   # OR use docker-compose
docker --version                    # for Airflow + Jenkins
git --version
```

### 1. Snowflake — Run scripts in order
```
Snowflake Worksheet → run snowflake/01_setup.sql
                    → run snowflake/02_raw_tables.sql
                    → run snowflake/05_staging_tables.sql
                    → run snowflake/03_streams.sql
                    → run snowflake/04_tasks.sql
                    → run snowflake/06_dynamic_tables.sql
```

### 2. Start the Python data generator
```bash
cd data_generator
cp .env.example .env          # fill in your Snowflake credentials
pip install -r requirements.txt
python generator.py           # streams 1 order/second into Snowflake RAW
```

### 3. Watch the pipeline run live
```sql
-- In Snowflake worksheet (run repeatedly):
-- snowflake/07_monitoring.sql
```

### 4. Run dbt transforms
```bash
cd dbt_retail
cp profiles.yml.example ~/.dbt/profiles.yml   # fill creds
dbt deps
dbt run
dbt test
dbt docs serve   # open the DAG in browser
```

### 5. Start Airflow
```bash
cd airflow
docker compose up -d
# open http://localhost:8080  (admin/admin)
# un-pause the 'retail_realtime' DAG
```

### 6. Set up Jenkins CI/CD
```
See ci_cd/SETUP.md for step-by-step.
```

---

## 📊 Proving It Works — Business Queries

Run these in Snowflake after 5+ minutes of the generator running:

```sql
-- Revenue in the last hour (from Dynamic Table, refreshes every 1 min):
SELECT * FROM RETAIL_DB.ANALYTICS.DT_REVENUE_BY_HOUR ORDER BY hour DESC LIMIT 5;

-- Star schema query (from dbt marts):
SELECT
    p.category,
    d.year_month,
    SUM(f.revenue) AS total_revenue,
    COUNT(*)       AS order_count
FROM RETAIL_DB.MARTS.FCT_ORDERS   f
JOIN RETAIL_DB.MARTS.DIM_PRODUCT  p ON f.product_key  = p.product_key
JOIN RETAIL_DB.MARTS.DIM_DATE     d ON f.date_key     = d.date_key
GROUP BY 1, 2
ORDER BY 2 DESC, 3 DESC;
```

---

## 🧑‍🏫 Teaching Flow

| Day | What you demo | "Break it on purpose" moment |
|---|---|---|
| 1 | Start generator, watch RAW tables fill, run Tasks manually | Pause a Task → show data backs up in stream |
| 2 | `dbt run --select staging`, show lineage DAG | Remove a source column → `dbt compile` fails |
| 3 | `dbt run --select marts`, run star schema query | Change the grain → explain why counts change |
| 4 | Airflow task graph, re-trigger a failed task | Kill the generator → stream sensor short-circuits |
| 5 | Push a bad model → Jenkins blocks the PR | Fix it → PR goes green → merge → prod updates |
