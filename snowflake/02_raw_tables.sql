-- =============================================================================
-- 02_raw_tables.sql  —  RAW landing zone.
-- These tables are 1:1 copies of the source system. Never transform here.
-- The Python generator writes into these tables.
-- =============================================================================

USE ROLE      TRANSFORMER;
USE WAREHOUSE RETAIL_WH;
USE DATABASE  RETAIL_DB;
USE SCHEMA    RAW;

-- ── CUSTOMERS ─────────────────────────────────────────────────────────────────
CREATE OR REPLACE TABLE CUSTOMERS (
    customer_id   NUMBER(10,0)       NOT NULL,
    first_name    VARCHAR(100),
    last_name     VARCHAR(100),
    email         VARCHAR(255),
    country       VARCHAR(100),
    signup_date   DATE,
    -- metadata columns added by all raw tables:
    _source       VARCHAR(50)        DEFAULT 'python_generator',
    _loaded_at    TIMESTAMP_NTZ(9)   DEFAULT CURRENT_TIMESTAMP(),
    CONSTRAINT pk_raw_customers PRIMARY KEY (customer_id)
);

-- ── PRODUCTS ──────────────────────────────────────────────────────────────────
CREATE OR REPLACE TABLE PRODUCTS (
    product_id    NUMBER(10,0)       NOT NULL,
    product_name  VARCHAR(255),
    category      VARCHAR(100),
    price         NUMBER(10,2),
    _source       VARCHAR(50)        DEFAULT 'python_generator',
    _loaded_at    TIMESTAMP_NTZ(9)   DEFAULT CURRENT_TIMESTAMP(),
    CONSTRAINT pk_raw_products PRIMARY KEY (product_id)
);

-- ── ORDERS ────────────────────────────────────────────────────────────────────
-- Uses UUID as order_id (no collision risk from concurrent generators).
CREATE OR REPLACE TABLE ORDERS (
    order_id      VARCHAR(36)        NOT NULL,   -- UUID
    customer_id   NUMBER(10,0),
    product_id    NUMBER(10,0),
    quantity      NUMBER(5,0),
    order_date    DATE,
    status        VARCHAR(30),
    created_at    TIMESTAMP_NTZ(9)   DEFAULT CURRENT_TIMESTAMP(),
    updated_at    TIMESTAMP_NTZ(9)   DEFAULT CURRENT_TIMESTAMP(),
    _source       VARCHAR(50)        DEFAULT 'python_generator',
    _loaded_at    TIMESTAMP_NTZ(9)   DEFAULT CURRENT_TIMESTAMP(),
    CONSTRAINT pk_raw_orders PRIMARY KEY (order_id)
);

-- ── Quick sanity checks ───────────────────────────────────────────────────────
SHOW TABLES IN SCHEMA RAW;
