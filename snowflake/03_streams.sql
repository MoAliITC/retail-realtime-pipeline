-- =============================================================================
-- 03_streams.sql  —  Snowflake Streams (CDC on RAW tables).
--
-- A Stream sits on top of a table and records every INSERT, UPDATE, DELETE
-- since the stream was last consumed (or created). When a Task reads the
-- stream, the offset advances automatically.
--
-- KEY METADATA COLUMNS added by streams:
--   METADATA$ACTION    — 'INSERT' or 'DELETE' (UPDATE = DELETE + INSERT)
--   METADATA$ISUPDATE  — TRUE if this row is part of an update pair
--   METADATA$ROW_ID    — internal unique row identifier
-- =============================================================================

USE ROLE      TRANSFORMER;
USE WAREHOUSE RETAIL_WH;
USE DATABASE  RETAIL_DB;

-- ── Stream on RAW.CUSTOMERS ───────────────────────────────────────────────────
-- APPEND_ONLY = FALSE → captures inserts AND updates AND deletes.
-- Use APPEND_ONLY = TRUE only when you know the source never updates/deletes.
CREATE OR REPLACE STREAM RAW.CUSTOMERS_STREAM
    ON TABLE RAW.CUSTOMERS
    APPEND_ONLY = FALSE
    COMMENT = 'CDC stream on raw customers';

-- ── Stream on RAW.PRODUCTS ────────────────────────────────────────────────────
CREATE OR REPLACE STREAM RAW.PRODUCTS_STREAM
    ON TABLE RAW.PRODUCTS
    APPEND_ONLY = FALSE
    COMMENT = 'CDC stream on raw products';

-- ── Stream on RAW.ORDERS ──────────────────────────────────────────────────────
-- Orders are both inserted (new orders) and updated (status changes).
-- We need APPEND_ONLY = FALSE to capture status updates.
CREATE OR REPLACE STREAM RAW.ORDERS_STREAM
    ON TABLE RAW.ORDERS
    APPEND_ONLY = FALSE
    COMMENT = 'CDC stream on raw orders — captures status changes too';

-- ── Verify ────────────────────────────────────────────────────────────────────
SHOW STREAMS IN DATABASE RETAIL_DB;

-- Check how many rows are waiting in each stream right now:
SELECT 'CUSTOMERS' AS stream, COUNT(*) AS pending_rows FROM RAW.CUSTOMERS_STREAM
UNION ALL
SELECT 'PRODUCTS',            COUNT(*) FROM RAW.PRODUCTS_STREAM
UNION ALL
SELECT 'ORDERS',              COUNT(*) FROM RAW.ORDERS_STREAM;

-- ── Teaching demo ─────────────────────────────────────────────────────────────
-- Run the generator for 30 seconds, then check:
--   SELECT * FROM RAW.ORDERS_STREAM LIMIT 10;
-- You will see:
--   - METADATA$ACTION  = 'INSERT' for new orders
--   - METADATA$ACTION  = 'DELETE' + 'INSERT' pair for status updates
-- Once a Task consumes the stream, those rows disappear from the stream view.
