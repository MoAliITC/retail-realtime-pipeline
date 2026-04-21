-- =============================================================================
-- 07_monitoring.sql  —  Paste and run these in a Snowflake worksheet
--                        to monitor the live pipeline.
-- Run these WHILE the Python generator is running for best effect.
-- =============================================================================

USE ROLE      TRANSFORMER;
USE WAREHOUSE RETAIL_WH;
USE DATABASE  RETAIL_DB;

-- ════════════════════════════════════════════════════════════════════════════
-- 1. How much data is in each layer right now?
-- ════════════════════════════════════════════════════════════════════════════
SELECT 'RAW.CUSTOMERS'     AS table_name, COUNT(*) AS rows FROM RAW.CUSTOMERS     UNION ALL
SELECT 'RAW.PRODUCTS',                   COUNT(*)         FROM RAW.PRODUCTS       UNION ALL
SELECT 'RAW.ORDERS',                     COUNT(*)         FROM RAW.ORDERS         UNION ALL
SELECT 'STAGING.CUSTOMERS',              COUNT(*)         FROM STAGING.CUSTOMERS  UNION ALL
SELECT 'STAGING.PRODUCTS',               COUNT(*)         FROM STAGING.PRODUCTS   UNION ALL
SELECT 'STAGING.ORDERS',                 COUNT(*)         FROM STAGING.ORDERS
ORDER BY 1;

-- ════════════════════════════════════════════════════════════════════════════
-- 2. How many rows are pending in each stream (not yet consumed by tasks)?
-- ════════════════════════════════════════════════════════════════════════════
SELECT 'CUSTOMERS_STREAM' AS stream, COUNT(*) AS pending FROM RAW.CUSTOMERS_STREAM UNION ALL
SELECT 'PRODUCTS_STREAM',            COUNT(*)            FROM RAW.PRODUCTS_STREAM  UNION ALL
SELECT 'ORDERS_STREAM',              COUNT(*)            FROM RAW.ORDERS_STREAM;

-- ════════════════════════════════════════════════════════════════════════════
-- 3. Task execution history (last 1 hour)
--    STATE: SUCCEEDED / FAILED / SKIPPED (skipped = stream was empty)
-- ════════════════════════════════════════════════════════════════════════════
SELECT
    NAME,
    STATE,
    SCHEDULED_TIME,
    QUERY_START_TIME,
    COMPLETED_TIME,
    DATEDIFF('second', QUERY_START_TIME, COMPLETED_TIME) AS run_seconds,
    ERROR_MESSAGE
FROM TABLE(INFORMATION_SCHEMA.TASK_HISTORY(
    SCHEDULED_TIME_RANGE_START => DATEADD('hour', -1, CURRENT_TIMESTAMP()),
    RESULT_LIMIT => 50
))
ORDER BY SCHEDULED_TIME DESC;

-- ════════════════════════════════════════════════════════════════════════════
-- 4. Dynamic Table refresh history
-- ════════════════════════════════════════════════════════════════════════════
SELECT
    NAME,
    STATE,
    REFRESH_START_TIME,
    REFRESH_END_TIME,
    ROWS_INSERTED,
    ROWS_DELETED
FROM TABLE(INFORMATION_SCHEMA.DYNAMIC_TABLE_REFRESH_HISTORY(
    NAME => 'RETAIL_DB.ANALYTICS.DT_REVENUE_BY_HOUR'
))
ORDER BY REFRESH_START_TIME DESC
LIMIT 10;

-- ════════════════════════════════════════════════════════════════════════════
-- 5. Orders by status (see the generator moving statuses in real time)
-- ════════════════════════════════════════════════════════════════════════════
SELECT status, COUNT(*) AS cnt FROM RAW.ORDERS GROUP BY status ORDER BY cnt DESC;

-- ════════════════════════════════════════════════════════════════════════════
-- 6. Orders per minute (throughput check)
-- ════════════════════════════════════════════════════════════════════════════
SELECT
    DATE_TRUNC('minute', created_at)  AS minute,
    COUNT(*)                           AS new_orders
FROM RAW.ORDERS
WHERE created_at >= DATEADD('hour', -1, CURRENT_TIMESTAMP())
GROUP BY 1
ORDER BY 1 DESC
LIMIT 20;

-- ════════════════════════════════════════════════════════════════════════════
-- 7. Pipeline lag check
--    How far behind is STAGING vs RAW?
-- ════════════════════════════════════════════════════════════════════════════
SELECT
    MAX(o._loaded_at)                            AS raw_latest,
    MAX(s._processed_at)                         AS staging_latest,
    DATEDIFF('second',
             MAX(s._processed_at),
             MAX(o._loaded_at))                  AS lag_seconds
FROM RAW.ORDERS     o
JOIN STAGING.ORDERS s ON o.order_id = s.order_id;

-- ════════════════════════════════════════════════════════════════════════════
-- 8. Credit usage (ACCOUNTADMIN only)
-- ════════════════════════════════════════════════════════════════════════════
-- USE ROLE ACCOUNTADMIN;
-- SELECT WAREHOUSE_NAME, SUM(CREDITS_USED) AS credits
-- FROM SNOWFLAKE.ACCOUNT_USAGE.WAREHOUSE_METERING_HISTORY
-- WHERE START_TIME >= DATEADD('day', -1, CURRENT_TIMESTAMP())
-- GROUP BY 1 ORDER BY 2 DESC;
