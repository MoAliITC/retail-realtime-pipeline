-- =============================================================================
-- 05_staging_tables.sql  —  STAGING layer tables.
-- Snowflake Tasks (04_tasks.sql) write into these.
-- dbt reads from these to build the MARTS star schema.
-- Run BEFORE 03_streams.sql and 04_tasks.sql.
-- =============================================================================

USE ROLE      TRANSFORMER;
USE WAREHOUSE RETAIL_WH;
USE DATABASE  RETAIL_DB;
USE SCHEMA    STAGING;

-- ── CUSTOMERS (staging) ───────────────────────────────────────────────────────
-- Tasks merge from the stream into this table (upsert logic).
CREATE OR REPLACE TABLE CUSTOMERS (
    customer_id   NUMBER(10,0)      NOT NULL PRIMARY KEY,
    first_name    VARCHAR(100),
    last_name     VARCHAR(100),
    full_name     VARCHAR(200)      AS (first_name || ' ' || last_name),
    email         VARCHAR(255),
    country       VARCHAR(100),
    signup_date   DATE,
    is_deleted    BOOLEAN           DEFAULT FALSE,
    _stream_action VARCHAR(10),     -- INSERT / UPDATE / DELETE
    _processed_at  TIMESTAMP_NTZ(9) DEFAULT CURRENT_TIMESTAMP()
);

-- ── PRODUCTS (staging) ────────────────────────────────────────────────────────
CREATE OR REPLACE TABLE PRODUCTS (
    product_id    NUMBER(10,0)      NOT NULL PRIMARY KEY,
    product_name  VARCHAR(255),
    category      VARCHAR(100),
    price         NUMBER(10,2),
    is_deleted    BOOLEAN           DEFAULT FALSE,
    _stream_action VARCHAR(10),
    _processed_at  TIMESTAMP_NTZ(9) DEFAULT CURRENT_TIMESTAMP()
);

-- ── ORDERS (staging) ──────────────────────────────────────────────────────────
-- This table receives every new/updated order from the stream.
-- dbt's incremental fct_orders reads from here.
CREATE OR REPLACE TABLE ORDERS (
    order_id      VARCHAR(36)       NOT NULL PRIMARY KEY,
    customer_id   NUMBER(10,0),
    product_id    NUMBER(10,0),
    quantity      NUMBER(5,0),
    order_date    DATE,
    status        VARCHAR(30),
    created_at    TIMESTAMP_NTZ(9),
    updated_at    TIMESTAMP_NTZ(9),
    _stream_action VARCHAR(10),
    _processed_at  TIMESTAMP_NTZ(9) DEFAULT CURRENT_TIMESTAMP()
);

SHOW TABLES IN SCHEMA STAGING;
