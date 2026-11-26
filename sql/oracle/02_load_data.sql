-- =============================================================================
-- Project 19: Food Delivery Analysis
-- Script 02: Data Load, SQL-Level Cleansing & Post-Load Reconciliation
-- Author: Rihan | Roll No.: 2500320100913 | Section: CSE 24
-- Target RDBMS: Oracle Database 19c / 21c
-- =============================================================================
-- USAGE OVERVIEW:
--   Option A (Recommended - Direct Processed CSV Load via SQL*Loader / SQL Developer):
--     Import data/processed/dim_*.csv and data/processed/fact_food_delivery_orders.csv
--     directly into DIM_RESTAURANTS, DIM_CUSTOMERS, DIM_DELIVERY_PARTNERS, DIM_DATE,
--     and FACT_DELIVERY_ORDERS.
--
--   Option B (ELT Pattern via STG_FOOD_DELIVERY_RAW):
--     Load data/raw/food_delivery_orders_raw.csv into STG_FOOD_DELIVERY_RAW
--     (e.g., via SQL*Loader or Oracle External Table), then execute the SQL
--     cleansing + deduplication + load statement below.
-- =============================================================================

-- Sample SQL*Loader invocation (run from project root in OS shell):
--   sqlldr userid=username/password@service control=sql/oracle/ctl/fact_delivery_orders.ctl (load order: dim_* first, then fact; skip header with OPTIONS(SKIP=1)) log=load_fact.log

-- -----------------------------------------------------------------------------
-- ELT Load from STG_FOOD_DELIVERY_RAW -> FACT_DELIVERY_ORDERS
-- Demonstrates SQL-level deduplication, missing-rating handling, and outlier filter
-- -----------------------------------------------------------------------------
INSERT /*+ APPEND */ INTO fact_delivery_orders (
    order_sk,
    order_id,
    date_key,
    restaurant_id,
    customer_id,
    partner_id,
    order_timestamp,
    delivered_timestamp,
    order_hour,
    time_slot,
    order_status,
    distance_km,
    prep_time_min,
    transit_time_min,
    delivery_time_min,
    promised_sla_min,
    delay_minutes,
    is_sla_breached,
    is_extreme_delay,
    delay_severity_band,
    delay_cause,
    weather_condition,
    traffic_density,
    order_amount_inr,
    discount_inr,
    net_amount_inr,
    payment_mode,
    customer_rating,
    delivery_rating,
    has_missing_rating
)
WITH parsed_stg AS (
    SELECT
        TRIM(order_id) AS clean_order_id,
        CASE
            WHEN INSTR(TRIM(order_timestamp), '/') > 0
            THEN TO_TIMESTAMP(TRIM(order_timestamp), 'DD/MM/YYYY HH24:MI:SS')
            ELSE TO_TIMESTAMP(TRIM(order_timestamp), 'YYYY-MM-DD HH24:MI:SS')
        END AS ord_ts,
        CASE
            WHEN TRIM(delivered_timestamp) IS NULL THEN NULL
            WHEN INSTR(TRIM(delivered_timestamp), '/') > 0
            THEN TO_TIMESTAMP(TRIM(delivered_timestamp), 'DD/MM/YYYY HH24:MI:SS')
            ELSE TO_TIMESTAMP(TRIM(delivered_timestamp), 'YYYY-MM-DD HH24:MI:SS')
        END AS deliv_ts,
        TRIM(restaurant_id) AS restaurant_id,
        TRIM(customer_id)   AS customer_id,
        TRIM(partner_id)    AS partner_id,
        TRIM(order_status)  AS order_status,
        distance_km,
        prep_time_min,
        transit_time_min,
        delivery_time_min,
        promised_sla_min,
        TRIM(weather_condition) AS weather_condition,
        TRIM(traffic_density)   AS traffic_density,
        TRIM(delay_cause)       AS delay_cause,
        order_amount_inr,
        GREATEST(NVL(discount_inr, 0), 0) AS discount_inr,
        TRIM(payment_mode)      AS payment_mode,
        -- Sanitize non-numeric strings ('N/A', 'null', '--') & out-of-range ratings
        CASE
            WHEN REGEXP_LIKE(TRIM(customer_rating), '^[0-9]+(\.[0-9]+)?$')
             AND TO_NUMBER(TRIM(customer_rating)) BETWEEN 1.0 AND 5.0
            THEN ROUND(TO_NUMBER(TRIM(customer_rating)), 1)
            ELSE NULL
        END AS clean_cust_rating,
        CASE
            WHEN REGEXP_LIKE(TRIM(delivery_rating), '^[0-9]+(\.[0-9]+)?$')
             AND TO_NUMBER(TRIM(delivery_rating)) BETWEEN 1.0 AND 5.0
            THEN ROUND(TO_NUMBER(TRIM(delivery_rating)), 1)
            ELSE NULL
        END AS clean_deliv_rating
    FROM stg_food_delivery_raw
),
dedup_id AS (
    SELECT
        p.*,
        ROW_NUMBER() OVER (
            PARTITION BY clean_order_id
            ORDER BY ord_ts ASC
        ) AS rn_id
    FROM parsed_stg p
),
dedup_window AS (
    SELECT
        d.*,
        LAG(ord_ts) OVER (
            PARTITION BY customer_id, restaurant_id, order_amount_inr
            ORDER BY ord_ts ASC, clean_order_id ASC
        ) AS prev_ord_ts
    FROM dedup_id d
    WHERE rn_id = 1
),
valid_orders AS (
    SELECT *
    FROM dedup_window
    WHERE (
        prev_ord_ts IS NULL
        OR (EXTRACT(DAY FROM (ord_ts - prev_ord_ts)) * 86400
          + EXTRACT(HOUR FROM (ord_ts - prev_ord_ts)) * 3600
          + EXTRACT(MINUTE FROM (ord_ts - prev_ord_ts)) * 60
          + EXTRACT(SECOND FROM (ord_ts - prev_ord_ts))) > 60
    )
      AND order_amount_inr > 0
      AND (
          order_status = 'Cancelled'
          OR (
              delivery_time_min BETWEEN 5.0 AND 240.0
              AND prep_time_min >= 2.0
              AND transit_time_min >= 2.0
              AND deliv_ts > ord_ts
          )
      )
)
SELECT
    ROW_NUMBER() OVER (ORDER BY ord_ts, clean_order_id) AS order_sk,
    clean_order_id AS order_id,
    TO_NUMBER(TO_CHAR(ord_ts, 'YYYYMMDD')) AS date_key,
    restaurant_id,
    customer_id,
    partner_id,
    ord_ts AS order_timestamp,
    deliv_ts AS delivered_timestamp,
    EXTRACT(HOUR FROM ord_ts) AS order_hour,
    CASE
        WHEN EXTRACT(HOUR FROM ord_ts) BETWEEN 6 AND 11  THEN 'Morning (06-11)'
        WHEN EXTRACT(HOUR FROM ord_ts) BETWEEN 12 AND 15 THEN 'Lunch Peak (12-15)'
        WHEN EXTRACT(HOUR FROM ord_ts) BETWEEN 16 AND 18 THEN 'Evening Snacks (16-18)'
        WHEN EXTRACT(HOUR FROM ord_ts) BETWEEN 19 AND 22 THEN 'Dinner Peak (19-22)'
        ELSE 'Late Night (23-05)'
    END AS time_slot,
    order_status,
    distance_km,
    prep_time_min,
    transit_time_min,
    delivery_time_min,
    promised_sla_min,
    CASE
        WHEN order_status IN ('Delivered', 'Delayed')
        THEN ROUND(GREATEST(0, delivery_time_min - promised_sla_min), 1)
        ELSE NULL
    END AS delay_minutes,
    CASE
        WHEN order_status IN ('Delivered', 'Delayed') AND delivery_time_min > promised_sla_min THEN 1
        ELSE 0
    END AS is_sla_breached,
    CASE
        WHEN order_status IN ('Delivered', 'Delayed') AND delivery_time_min > 60.0 THEN 1
        ELSE 0
    END AS is_extreme_delay,
    CASE
        WHEN order_status = 'Cancelled' THEN 'Cancelled'
        WHEN delivery_time_min <= promised_sla_min THEN 'On Time'
        WHEN (delivery_time_min - promised_sla_min) <= 15 THEN 'Minor Delay (1-15m)'
        WHEN (delivery_time_min - promised_sla_min) <= 30 THEN 'Moderate Delay (16-30m)'
        ELSE 'Severe Delay (>30m)'
    END AS delay_severity_band,
    delay_cause,
    weather_condition,
    traffic_density,
    order_amount_inr,
    discount_inr,
    ROUND(order_amount_inr - discount_inr, 2) AS net_amount_inr,
    payment_mode,
    clean_cust_rating AS customer_rating,
    clean_deliv_rating AS delivery_rating,
    CASE
        WHEN order_status IN ('Delivered', 'Delayed') AND clean_cust_rating IS NULL THEN 1
        ELSE 0
    END AS has_missing_rating
FROM valid_orders;

COMMIT;

-- -----------------------------------------------------------------------------
-- Post-Load Reconciliation Checks
-- -----------------------------------------------------------------------------
SELECT 'dim_restaurants'       AS table_name, COUNT(*) AS row_count FROM dim_restaurants
UNION ALL
SELECT 'dim_customers'         AS table_name, COUNT(*) AS row_count FROM dim_customers
UNION ALL
SELECT 'dim_delivery_partners' AS table_name, COUNT(*) AS row_count FROM dim_delivery_partners
UNION ALL
SELECT 'dim_date'              AS table_name, COUNT(*) AS row_count FROM dim_date
UNION ALL
SELECT 'fact_delivery_orders'  AS table_name, COUNT(*) AS row_count FROM fact_delivery_orders;

-- Verify zero duplicate order_ids and zero orphan restaurant foreign keys
SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT order_id) AS distinct_order_ids,
    SUM(CASE WHEN r.restaurant_id IS NULL THEN 1 ELSE 0 END) AS orphan_restaurant_fks
FROM fact_delivery_orders f
LEFT JOIN dim_restaurants r ON f.restaurant_id = r.restaurant_id;
