-- =============================================================================
-- 06_dynamic_tables.sql  —  Snowflake Dynamic Tables (real-time aggregations).
--
-- A Dynamic Table is like a materialized view that auto-refreshes.
-- You specify TARGET_LAG — how stale the data can be.
-- Snowflake handles scheduling, incremental refresh, and dependency tracking.
--
-- These tables sit in the ANALYTICS schema and read directly from RAW.ORDERS
-- so that real-time numbers don't wait for the dbt hourly run.
-- =============================================================================

USE ROLE      TRANSFORMER;
USE WAREHOUSE RETAIL_WH;
USE DATABASE  RETAIL_DB;

-- ── 1. Revenue by hour (refreshes every 1 minute) ─────────────────────────────
-- Answers: "How much revenue are we generating per hour right now?"
CREATE OR REPLACE DYNAMIC TABLE ANALYTICS.DT_REVENUE_BY_HOUR
    TARGET_LAG  = '1 minute'
    WAREHOUSE   = RETAIL_WH
    COMMENT     = 'Rolling hourly revenue — max 1-minute lag'
AS
SELECT
    DATE_TRUNC('hour', o.created_at)    AS hour,
    p.category,
    COUNT(*)                             AS order_count,
    SUM(o.quantity)                      AS units_sold,
    SUM(o.quantity * p.price)            AS gross_revenue,
    SUM(CASE WHEN o.status = 'returned'
             THEN o.quantity * p.price
             ELSE 0 END)                 AS returns_value,
    SUM(o.quantity * p.price)
      - SUM(CASE WHEN o.status = 'returned'
                 THEN o.quantity * p.price
                 ELSE 0 END)             AS net_revenue
FROM RAW.ORDERS   o
JOIN RAW.PRODUCTS p ON o.product_id = p.product_id
WHERE o.status NOT IN ('pending', 'cancelled')
GROUP BY 1, 2;

-- ── 2. Top products (refreshes every 1 minute) ────────────────────────────────
-- Answers: "What are the top-selling products today?"
CREATE OR REPLACE DYNAMIC TABLE ANALYTICS.DT_TOP_PRODUCTS
    TARGET_LAG  = '1 minute'
    WAREHOUSE   = RETAIL_WH
    COMMENT     = 'Top products by revenue today — max 1-minute lag'
AS
SELECT
    p.product_id,
    p.product_name,
    p.category,
    p.price                              AS list_price,
    COUNT(o.order_id)                    AS order_count,
    SUM(o.quantity)                      AS units_sold,
    SUM(o.quantity * p.price)            AS revenue,
    RANK() OVER (ORDER BY SUM(o.quantity * p.price) DESC) AS revenue_rank
FROM RAW.ORDERS   o
JOIN RAW.PRODUCTS p ON o.product_id = p.product_id
WHERE o.order_date = CURRENT_DATE()
  AND o.status = 'completed'
GROUP BY 1, 2, 3, 4;

-- ── 3. Customer spend (refreshes every 5 minutes) ─────────────────────────────
-- Answers: "Who are our highest-value customers?"
CREATE OR REPLACE DYNAMIC TABLE ANALYTICS.DT_CUSTOMER_SPEND
    TARGET_LAG  = '5 minutes'
    WAREHOUSE   = RETAIL_WH
    COMMENT     = 'Lifetime spend per customer — max 5-minute lag'
AS
SELECT
    c.customer_id,
    c.first_name || ' ' || c.last_name  AS customer_name,
    c.country,
    c.signup_date,
    COUNT(o.order_id)                   AS total_orders,
    SUM(o.quantity)                     AS total_units,
    SUM(o.quantity * p.price)           AS lifetime_revenue,
    MAX(o.order_date)                   AS last_order_date,
    DATEDIFF('day', c.signup_date, MAX(o.order_date)) AS days_since_signup
FROM RAW.CUSTOMERS c
LEFT JOIN RAW.ORDERS   o ON c.customer_id = o.customer_id
                         AND o.status = 'completed'
LEFT JOIN RAW.PRODUCTS p ON o.product_id  = p.product_id
GROUP BY 1, 2, 3, 4;

-- ── Verify ────────────────────────────────────────────────────────────────────
SHOW DYNAMIC TABLES IN SCHEMA ANALYTICS;

-- Check refresh history:
-- SELECT * FROM TABLE(INFORMATION_SCHEMA.DYNAMIC_TABLE_REFRESH_HISTORY(
--     NAME => 'RETAIL_DB.ANALYTICS.DT_REVENUE_BY_HOUR'
-- )) ORDER BY REFRESH_START_TIME DESC LIMIT 10;

-- ── Live query (run after 2+ minutes of generator running) ────────────────────
SELECT * FROM ANALYTICS.DT_REVENUE_BY_HOUR ORDER BY hour DESC LIMIT 5;
SELECT * FROM ANALYTICS.DT_TOP_PRODUCTS    ORDER BY revenue_rank LIMIT 5;
