-- =============================================================================
-- 01_setup.sql  —  Run ONCE as ACCOUNTADMIN.
-- Creates warehouse, database, all schemas, and a dedicated TRANSFORMER role.
-- =============================================================================

USE ROLE ACCOUNTADMIN;

-- ── 1. Virtual Warehouse ──────────────────────────────────────────────────────
-- X-SMALL is enough for training. Scale up to SMALL/MEDIUM in production.
CREATE WAREHOUSE IF NOT EXISTS RETAIL_WH
    WAREHOUSE_SIZE    = 'XSMALL'
    AUTO_SUSPEND      = 60          -- suspend after 60s idle (saves credits)
    AUTO_RESUME       = TRUE
    INITIALLY_SUSPENDED = TRUE
    COMMENT = 'Training warehouse for the retail pipeline';

-- ── 2. Database ───────────────────────────────────────────────────────────────
CREATE DATABASE IF NOT EXISTS RETAIL_DB
    COMMENT = 'Retail analytics — RAW / STAGING / MARTS / ANALYTICS';

USE DATABASE RETAIL_DB;

-- ── 3. Schemas (medallion layers) ─────────────────────────────────────────────
-- RAW       : exact copy of source. Python generator writes here.
-- STAGING   : Snowflake Tasks write cleaned data here. dbt reads from here.
-- MARTS     : dbt writes the star schema here.
-- ANALYTICS : Dynamic Tables for real-time aggregations. No dbt needed.
CREATE SCHEMA IF NOT EXISTS RAW;
CREATE SCHEMA IF NOT EXISTS STAGING;
CREATE SCHEMA IF NOT EXISTS MARTS;
CREATE SCHEMA IF NOT EXISTS ANALYTICS;

-- ── 4. TRANSFORMER role (used by dbt, Airflow, Python generator) ──────────────
CREATE ROLE IF NOT EXISTS TRANSFORMER;

GRANT USAGE  ON WAREHOUSE RETAIL_WH  TO ROLE TRANSFORMER;
GRANT USAGE  ON DATABASE  RETAIL_DB  TO ROLE TRANSFORMER;

GRANT ALL ON SCHEMA RETAIL_DB.RAW       TO ROLE TRANSFORMER;
GRANT ALL ON SCHEMA RETAIL_DB.STAGING   TO ROLE TRANSFORMER;
GRANT ALL ON SCHEMA RETAIL_DB.MARTS     TO ROLE TRANSFORMER;
GRANT ALL ON SCHEMA RETAIL_DB.ANALYTICS TO ROLE TRANSFORMER;

-- Future grants so new tables/views are automatically accessible:
GRANT ALL ON FUTURE TABLES   IN SCHEMA RETAIL_DB.RAW       TO ROLE TRANSFORMER;
GRANT ALL ON FUTURE TABLES   IN SCHEMA RETAIL_DB.STAGING   TO ROLE TRANSFORMER;
GRANT ALL ON FUTURE TABLES   IN SCHEMA RETAIL_DB.MARTS     TO ROLE TRANSFORMER;
GRANT ALL ON FUTURE VIEWS    IN SCHEMA RETAIL_DB.STAGING   TO ROLE TRANSFORMER;
GRANT ALL ON FUTURE VIEWS    IN SCHEMA RETAIL_DB.MARTS     TO ROLE TRANSFORMER;
GRANT ALL ON FUTURE DYNAMIC TABLES IN SCHEMA RETAIL_DB.ANALYTICS TO ROLE TRANSFORMER;

-- Grant the role to your user so you can switch to it:
GRANT ROLE TRANSFORMER TO USER CURRENT_USER();

-- ── 5. Verify ─────────────────────────────────────────────────────────────────
SHOW WAREHOUSES LIKE 'RETAIL_WH';
SHOW SCHEMAS   IN DATABASE RETAIL_DB;
SHOW ROLES     LIKE 'TRANSFORMER';

-- Switch to TRANSFORMER for the rest of the scripts:
-- USE ROLE TRANSFORMER;
