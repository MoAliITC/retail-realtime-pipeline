-- =============================================================================
-- 04_tasks.sql  —  Snowflake Tasks (micro-batch processing of streams).
--
-- Tasks run SQL on a schedule. The magic line:
--   WHEN SYSTEM$STREAM_HAS_DATA('RAW.ORDERS_STREAM')
-- means the task SKIPS if there is nothing in the stream — saving credits.
--
-- Task chain (runs sequentially, every 1 minute):
--   PROCESS_CUSTOMERS_TASK
--   PROCESS_PRODUCTS_TASK
--   PROCESS_ORDERS_TASK        (depends on nothing — runs in parallel with above)
--
-- Note: Tasks are SUSPENDED by default. Run ALTER TASK ... RESUME at the end.
-- =============================================================================

USE ROLE      TRANSFORMER;
USE WAREHOUSE RETAIL_WH;
USE DATABASE  RETAIL_DB;

-- ── Task 1: CUSTOMERS ─────────────────────────────────────────────────────────
CREATE OR REPLACE TASK PROCESS_CUSTOMERS_TASK
    WAREHOUSE = RETAIL_WH
    SCHEDULE  = '1 minute'
    WHEN SYSTEM$STREAM_HAS_DATA('RAW.CUSTOMERS_STREAM')
AS
MERGE INTO STAGING.CUSTOMERS AS tgt
USING (
    -- For updates, Snowflake emits a DELETE+INSERT pair in the stream.
    -- We pick the final INSERT row (METADATA$ACTION='INSERT').
    SELECT
        customer_id,
        INITCAP(TRIM(first_name))   AS first_name,
        INITCAP(TRIM(last_name))    AS last_name,
        LOWER(TRIM(email))          AS email,
        UPPER(TRIM(country))        AS country,
        signup_date,
        METADATA$ACTION             AS stream_action,
        METADATA$ISUPDATE           AS is_update
    FROM RAW.CUSTOMERS_STREAM
    WHERE METADATA$ACTION = 'INSERT'    -- pick the 'after' row for updates
) AS src ON tgt.customer_id = src.customer_id
WHEN MATCHED THEN UPDATE SET
    first_name     = src.first_name,
    last_name      = src.last_name,
    email          = src.email,
    country        = src.country,
    signup_date    = src.signup_date,
    _stream_action = 'UPDATE',
    _processed_at  = CURRENT_TIMESTAMP()
WHEN NOT MATCHED THEN INSERT
    (customer_id, first_name, last_name, email, country,
     signup_date, _stream_action, _processed_at)
VALUES
    (src.customer_id, src.first_name, src.last_name, src.email,
     src.country, src.signup_date, 'INSERT', CURRENT_TIMESTAMP());

-- ── Task 2: PRODUCTS ──────────────────────────────────────────────────────────
CREATE OR REPLACE TASK PROCESS_PRODUCTS_TASK
    WAREHOUSE = RETAIL_WH
    SCHEDULE  = '1 minute'
    WHEN SYSTEM$STREAM_HAS_DATA('RAW.PRODUCTS_STREAM')
AS
MERGE INTO STAGING.PRODUCTS AS tgt
USING (
    SELECT
        product_id,
        TRIM(product_name)  AS product_name,
        TRIM(category)      AS category,
        price,
        METADATA$ACTION     AS stream_action
    FROM RAW.PRODUCTS_STREAM
    WHERE METADATA$ACTION = 'INSERT'
) AS src ON tgt.product_id = src.product_id
WHEN MATCHED THEN UPDATE SET
    product_name   = src.product_name,
    category       = src.category,
    price          = src.price,
    _stream_action = 'UPDATE',
    _processed_at  = CURRENT_TIMESTAMP()
WHEN NOT MATCHED THEN INSERT
    (product_id, product_name, category, price, _stream_action, _processed_at)
VALUES
    (src.product_id, src.product_name, src.category, src.price,
     'INSERT', CURRENT_TIMESTAMP());

-- ── Task 3: ORDERS ────────────────────────────────────────────────────────────
-- Orders are high-frequency. This task also runs every 1 minute.
CREATE OR REPLACE TASK PROCESS_ORDERS_TASK
    WAREHOUSE = RETAIL_WH
    SCHEDULE  = '1 minute'
    WHEN SYSTEM$STREAM_HAS_DATA('RAW.ORDERS_STREAM')
AS
MERGE INTO STAGING.ORDERS AS tgt
USING (
    SELECT
        order_id,
        customer_id,
        product_id,
        quantity,
        order_date,
        LOWER(TRIM(status))  AS status,
        created_at,
        updated_at,
        METADATA$ACTION      AS stream_action
    FROM RAW.ORDERS_STREAM
    WHERE METADATA$ACTION = 'INSERT'
) AS src ON tgt.order_id = src.order_id
WHEN MATCHED THEN UPDATE SET
    status         = src.status,
    updated_at     = src.updated_at,
    _stream_action = 'UPDATE',
    _processed_at  = CURRENT_TIMESTAMP()
WHEN NOT MATCHED THEN INSERT
    (order_id, customer_id, product_id, quantity, order_date,
     status, created_at, updated_at, _stream_action, _processed_at)
VALUES
    (src.order_id, src.customer_id, src.product_id, src.quantity,
     src.order_date, src.status, src.created_at, src.updated_at,
     'INSERT', CURRENT_TIMESTAMP());

-- ── RESUME ALL TASKS ──────────────────────────────────────────────────────────
-- Tasks start in SUSPENDED state. Resume them to activate the schedule.
ALTER TASK PROCESS_CUSTOMERS_TASK RESUME;
ALTER TASK PROCESS_PRODUCTS_TASK  RESUME;
ALTER TASK PROCESS_ORDERS_TASK    RESUME;

-- ── Verify ────────────────────────────────────────────────────────────────────
SHOW TASKS IN DATABASE RETAIL_DB;

-- Check task history (after a few minutes):
-- SELECT * FROM TABLE(INFORMATION_SCHEMA.TASK_HISTORY(
--     SCHEDULED_TIME_RANGE_START => DATEADD('hour', -1, CURRENT_TIMESTAMP()),
--     RESULT_LIMIT => 20
-- )) ORDER BY SCHEDULED_TIME DESC;

-- ── HOW TO PAUSE (stop credit burn after training) ────────────────────────────
-- ALTER TASK PROCESS_CUSTOMERS_TASK SUSPEND;
-- ALTER TASK PROCESS_PRODUCTS_TASK  SUSPEND;
-- ALTER TASK PROCESS_ORDERS_TASK    SUSPEND;
