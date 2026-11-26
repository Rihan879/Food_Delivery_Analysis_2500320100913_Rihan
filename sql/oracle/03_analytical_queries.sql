-- =============================================================================
-- Project 19: Food Delivery Analysis
-- Script 03: Core Analytical SQL Queries (Ratings, Delivery Time, Top 10, Delays)
-- Author: Rihan | Roll No.: 2500320100913 | Section: CSE 24
-- Target RDBMS: Oracle Database 19c / 21c
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Q1. Executive Platform KPI Scorecard
-- -----------------------------------------------------------------------------
SELECT
    COUNT(*) AS total_orders,
    SUM(CASE WHEN order_status IN ('Delivered', 'Delayed') THEN 1 ELSE 0 END) AS completed_orders,
    SUM(CASE WHEN order_status = 'Cancelled' THEN 1 ELSE 0 END) AS cancelled_orders,
    ROUND(100.0 * SUM(CASE WHEN order_status = 'Cancelled' THEN 1 ELSE 0 END) / COUNT(*), 2) AS cancellation_rate_pct,
    ROUND(100.0 * SUM(CASE WHEN order_status IN ('Delivered', 'Delayed') AND is_sla_breached = 0 THEN 1 ELSE 0 END) /
          NULLIF(SUM(CASE WHEN order_status IN ('Delivered', 'Delayed') THEN 1 ELSE 0 END), 0), 2) AS sla_compliance_pct,
    ROUND(AVG(CASE WHEN order_status IN ('Delivered', 'Delayed') THEN delivery_time_min END), 2) AS avg_delivery_time_min,
    ROUND(MEDIAN(CASE WHEN order_status IN ('Delivered', 'Delayed') THEN delivery_time_min END), 2) AS median_delivery_time_min,
    ROUND(AVG(CASE WHEN order_status IN ('Delivered', 'Delayed') THEN customer_rating END), 2) AS avg_customer_rating,
    SUM(CASE WHEN order_status IN ('Delivered', 'Delayed') THEN has_missing_rating ELSE 0 END) AS missing_rating_orders,
    SUM(CASE WHEN order_status IN ('Delivered', 'Delayed') THEN is_extreme_delay ELSE 0 END) AS extreme_delay_orders_gt60m,
    ROUND(SUM(CASE WHEN order_status IN ('Delivered', 'Delayed') THEN net_amount_inr ELSE 0 END), 2) AS total_completed_revenue_inr
FROM fact_delivery_orders;


-- -----------------------------------------------------------------------------
-- Q2. Restaurant-Level Average Delivery Time & Customer Rating (All 40 Restaurants)
-- -----------------------------------------------------------------------------
SELECT
    r.restaurant_id,
    r.restaurant_name,
    r.city,
    r.cuisine_type,
    r.partner_tier,
    COUNT(CASE WHEN f.order_status IN ('Delivered', 'Delayed') THEN 1 END) AS completed_orders,
    COUNT(CASE WHEN f.order_status IN ('Delivered', 'Delayed') THEN f.customer_rating END) AS rated_orders,
    ROUND(AVG(CASE WHEN f.order_status IN ('Delivered', 'Delayed') THEN f.delivery_time_min END), 2) AS avg_delivery_time_min,
    ROUND(AVG(CASE WHEN f.order_status IN ('Delivered', 'Delayed') THEN f.prep_time_min END), 2) AS avg_prep_time_min,
    ROUND(AVG(CASE WHEN f.order_status IN ('Delivered', 'Delayed') THEN f.transit_time_min END), 2) AS avg_transit_time_min,
    ROUND(AVG(CASE WHEN f.order_status IN ('Delivered', 'Delayed') THEN f.customer_rating END), 2) AS avg_customer_rating,
    ROUND(AVG(CASE WHEN f.order_status IN ('Delivered', 'Delayed') THEN f.delivery_rating END), 2) AS avg_delivery_rating,
    ROUND(100.0 * SUM(CASE WHEN f.order_status IN ('Delivered', 'Delayed') AND f.is_sla_breached = 0 THEN 1 ELSE 0 END) /
          NULLIF(COUNT(CASE WHEN f.order_status IN ('Delivered', 'Delayed') THEN 1 END), 0), 2) AS sla_compliance_pct
FROM fact_delivery_orders f
JOIN dim_restaurants r ON f.restaurant_id = r.restaurant_id
GROUP BY r.restaurant_id, r.restaurant_name, r.city, r.cuisine_type, r.partner_tier
ORDER BY avg_customer_rating DESC, avg_delivery_time_min ASC;


-- -----------------------------------------------------------------------------
-- Q3. Top 10 Restaurants Ranking (Composite Score: 50% Rating + 35% SLA + 15% Speed)
--     Eligibility threshold: >= 30 completed orders
-- -----------------------------------------------------------------------------
WITH restaurant_kpis AS (
    SELECT
        r.restaurant_id,
        r.restaurant_name,
        r.city,
        r.zone,
        r.cuisine_type,
        r.partner_tier,
        COUNT(*) AS completed_orders,
        COUNT(f.customer_rating) AS rated_orders,
        ROUND(AVG(f.delivery_time_min), 2) AS avg_delivery_time_min,
        ROUND(AVG(f.customer_rating), 2) AS avg_customer_rating,
        ROUND(100.0 * SUM(CASE WHEN f.is_sla_breached = 0 THEN 1 ELSE 0 END) / COUNT(*), 2) AS sla_compliance_pct,
        ROUND(100.0 * SUM(f.is_extreme_delay) / COUNT(*), 2) AS extreme_delay_pct,
        ROUND(SUM(f.net_amount_inr), 2) AS total_revenue_inr
    FROM fact_delivery_orders f
    JOIN dim_restaurants r ON f.restaurant_id = r.restaurant_id
    WHERE f.order_status IN ('Delivered', 'Delayed')
    GROUP BY r.restaurant_id, r.restaurant_name, r.city, r.zone, r.cuisine_type, r.partner_tier
    HAVING COUNT(*) >= 30
),
scored_restaurants AS (
    SELECT
        rk.*,
        ROUND(
            ((rk.avg_customer_rating / 5.0) * 50.0)
            + ((rk.sla_compliance_pct / 100.0) * 35.0)
            + (LEAST(1.0, GREATEST(0.0, 1.0 - ((rk.avg_delivery_time_min - 20.0) / 40.0))) * 15.0),
            2
        ) AS performance_score
    FROM restaurant_kpis rk
)
SELECT
    DENSE_RANK() OVER (ORDER BY performance_score DESC, avg_customer_rating DESC, sla_compliance_pct DESC) AS overall_rank,
    restaurant_id,
    restaurant_name,
    city,
    cuisine_type,
    completed_orders,
    avg_delivery_time_min,
    avg_customer_rating,
    sla_compliance_pct,
    extreme_delay_pct,
    performance_score,
    total_revenue_inr
FROM scored_restaurants
ORDER BY overall_rank ASC
FETCH FIRST 10 ROWS ONLY;


-- -----------------------------------------------------------------------------
-- Q4. Bottom 5 Restaurants Requiring Operational Intervention
-- -----------------------------------------------------------------------------
WITH restaurant_kpis AS (
    SELECT
        r.restaurant_id,
        r.restaurant_name,
        r.city,
        r.cuisine_type,
        r.partner_tier,
        COUNT(*) AS completed_orders,
        ROUND(AVG(f.delivery_time_min), 2) AS avg_delivery_time_min,
        ROUND(AVG(f.prep_time_min), 2) AS avg_prep_time_min,
        ROUND(AVG(f.customer_rating), 2) AS avg_customer_rating,
        ROUND(100.0 * SUM(CASE WHEN f.is_sla_breached = 0 THEN 1 ELSE 0 END) / COUNT(*), 2) AS sla_compliance_pct,
        ROUND(100.0 * SUM(f.is_extreme_delay) / COUNT(*), 2) AS extreme_delay_pct
    FROM fact_delivery_orders f
    JOIN dim_restaurants r ON f.restaurant_id = r.restaurant_id
    WHERE f.order_status IN ('Delivered', 'Delayed')
    GROUP BY r.restaurant_id, r.restaurant_name, r.city, r.cuisine_type, r.partner_tier
)
SELECT
    restaurant_id,
    restaurant_name,
    city,
    cuisine_type,
    partner_tier,
    completed_orders,
    avg_delivery_time_min,
    avg_prep_time_min,
    avg_customer_rating,
    sla_compliance_pct,
    extreme_delay_pct
FROM restaurant_kpis
ORDER BY sla_compliance_pct ASC, avg_customer_rating ASC
FETCH FIRST 5 ROWS ONLY;


-- -----------------------------------------------------------------------------
-- Q5. Verification Audit Query: 5 Sample Restaurants (RST-001 through RST-005)
--     Exposes raw numerator & denominator sums for manual reconciliation
-- -----------------------------------------------------------------------------
SELECT
    r.restaurant_id,
    r.restaurant_name,
    COUNT(*) AS completed_orders,
    ROUND(SUM(f.delivery_time_min), 1) AS sum_delivery_time_min,
    ROUND(AVG(f.delivery_time_min), 2) AS avg_delivery_time_min,
    COUNT(f.customer_rating) AS rated_orders,
    SUM(f.has_missing_rating) AS missing_rating_orders,
    ROUND(SUM(f.customer_rating), 1) AS sum_customer_rating,
    ROUND(AVG(f.customer_rating), 2) AS avg_customer_rating,
    SUM(CASE WHEN f.is_sla_breached = 0 THEN 1 ELSE 0 END) AS on_time_orders,
    ROUND(100.0 * SUM(CASE WHEN f.is_sla_breached = 0 THEN 1 ELSE 0 END) / COUNT(*), 2) AS sla_compliance_pct
FROM fact_delivery_orders f
JOIN dim_restaurants r ON f.restaurant_id = r.restaurant_id
WHERE f.order_status IN ('Delivered', 'Delayed')
  AND f.restaurant_id IN ('RST-001', 'RST-002', 'RST-003', 'RST-004', 'RST-005')
GROUP BY r.restaurant_id, r.restaurant_name
ORDER BY r.restaurant_id ASC;


-- -----------------------------------------------------------------------------
-- Q6. Delay Causes Summary (Volume, Share %, Delay Severity, Rating Impact)
-- -----------------------------------------------------------------------------
SELECT
    delay_cause,
    COUNT(*) AS delayed_orders,
    ROUND(100.0 * RATIO_TO_REPORT(COUNT(*)) OVER (), 2) AS pct_share_of_delays,
    ROUND(AVG(delay_minutes), 2) AS avg_delay_minutes,
    ROUND(AVG(delivery_time_min), 2) AS avg_total_delivery_min,
    SUM(is_extreme_delay) AS extreme_delay_orders,
    ROUND(AVG(customer_rating), 2) AS avg_customer_rating
FROM fact_delivery_orders
WHERE order_status = 'Delayed'
GROUP BY delay_cause
ORDER BY delayed_orders DESC;


-- -----------------------------------------------------------------------------
-- Q7. City, Weather, and Meal-Time Slot Performance Breakdown
-- -----------------------------------------------------------------------------
-- 7A. City Summary
SELECT
    r.city,
    COUNT(*) AS completed_orders,
    ROUND(AVG(f.delivery_time_min), 2) AS avg_delivery_time_min,
    ROUND(AVG(f.customer_rating), 2) AS avg_customer_rating,
    ROUND(100.0 * SUM(CASE WHEN f.is_sla_breached = 0 THEN 1 ELSE 0 END) / COUNT(*), 2) AS sla_compliance_pct,
    SUM(f.is_extreme_delay) AS extreme_delays
FROM fact_delivery_orders f
JOIN dim_restaurants r ON f.restaurant_id = r.restaurant_id
WHERE f.order_status IN ('Delivered', 'Delayed')
GROUP BY r.city
ORDER BY sla_compliance_pct DESC;

-- 7B. Weather & Traffic Impact
SELECT
    weather_condition,
    traffic_density,
    COUNT(*) AS completed_orders,
    ROUND(AVG(delivery_time_min), 2) AS avg_delivery_time_min,
    ROUND(100.0 * SUM(is_sla_breached) / COUNT(*), 2) AS delay_rate_pct,
    ROUND(AVG(customer_rating), 2) AS avg_customer_rating
FROM fact_delivery_orders
WHERE order_status IN ('Delivered', 'Delayed')
GROUP BY weather_condition, traffic_density
ORDER BY avg_delivery_time_min DESC;

-- 7C. Time Slot Performance
SELECT
    time_slot,
    COUNT(*) AS completed_orders,
    ROUND(AVG(prep_time_min), 2) AS avg_prep_min,
    ROUND(AVG(transit_time_min), 2) AS avg_transit_min,
    ROUND(AVG(delivery_time_min), 2) AS avg_delivery_time_min,
    ROUND(100.0 * SUM(CASE WHEN is_sla_breached = 0 THEN 1 ELSE 0 END) / COUNT(*), 2) AS sla_compliance_pct
FROM fact_delivery_orders
WHERE order_status IN ('Delivered', 'Delayed')
GROUP BY time_slot
ORDER BY avg_delivery_time_min DESC;


-- -----------------------------------------------------------------------------
-- Q8. Monthly Trend with Month-over-Month Delivery Time Delta (Window Function)
-- -----------------------------------------------------------------------------
WITH monthly_metrics AS (
    SELECT
        d.year_month,
        COUNT(*) AS completed_orders,
        ROUND(AVG(f.delivery_time_min), 2) AS avg_delivery_time_min,
        ROUND(AVG(f.customer_rating), 2) AS avg_customer_rating,
        ROUND(100.0 * SUM(CASE WHEN f.is_sla_breached = 0 THEN 1 ELSE 0 END) / COUNT(*), 2) AS sla_compliance_pct,
        ROUND(SUM(f.net_amount_inr), 2) AS monthly_revenue_inr
    FROM fact_delivery_orders f
    JOIN dim_date d ON f.date_key = d.date_key
    WHERE f.order_status IN ('Delivered', 'Delayed')
    GROUP BY d.year_month
)
SELECT
    year_month,
    completed_orders,
    avg_delivery_time_min,
    ROUND(avg_delivery_time_min - LAG(avg_delivery_time_min) OVER (ORDER BY year_month), 2) AS mom_delivery_time_delta,
    avg_customer_rating,
    sla_compliance_pct,
    monthly_revenue_inr
FROM monthly_metrics
ORDER BY year_month ASC;
