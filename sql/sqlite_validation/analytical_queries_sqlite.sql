-- =============================================================================
-- Project 19: Food Delivery Analysis
-- Executable SQLite Analytical Queries (Local Validation Mirror of Oracle SQL)
-- Author: Rihan | Roll No.: 2500320100913 | Section: CSE 24
-- =============================================================================

-- [QUERY: platform_kpis]
SELECT
    COUNT(*) AS total_orders,
    SUM(CASE WHEN order_status IN ('Delivered', 'Delayed') THEN 1 ELSE 0 END) AS completed_orders,
    SUM(CASE WHEN order_status = 'Cancelled' THEN 1 ELSE 0 END) AS cancelled_orders,
    ROUND(100.0 * SUM(CASE WHEN order_status = 'Cancelled' THEN 1 ELSE 0 END) / COUNT(*), 2) AS cancellation_rate_pct,
    ROUND(100.0 * SUM(CASE WHEN order_status IN ('Delivered', 'Delayed') AND is_sla_breached = 0 THEN 1 ELSE 0 END) /
          NULLIF(SUM(CASE WHEN order_status IN ('Delivered', 'Delayed') THEN 1 ELSE 0 END), 0), 2) AS sla_compliance_pct,
    ROUND(AVG(CASE WHEN order_status IN ('Delivered', 'Delayed') THEN delivery_time_min END), 2) AS avg_delivery_time_min,
    ROUND(AVG(CASE WHEN order_status IN ('Delivered', 'Delayed') THEN customer_rating END), 2) AS avg_customer_rating,
    SUM(CASE WHEN order_status IN ('Delivered', 'Delayed') THEN has_missing_rating ELSE 0 END) AS missing_rating_orders,
    SUM(CASE WHEN order_status IN ('Delivered', 'Delayed') THEN is_extreme_delay ELSE 0 END) AS extreme_delay_orders_gt60m,
    ROUND(SUM(CASE WHEN order_status IN ('Delivered', 'Delayed') THEN net_amount_inr ELSE 0 END), 2) AS total_completed_revenue_inr
FROM fact_delivery_orders;

-- [QUERY: top10_restaurants]
WITH restaurant_kpis AS (
    SELECT
        r.restaurant_id,
        r.restaurant_name,
        r.city,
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
    GROUP BY r.restaurant_id, r.restaurant_name, r.city, r.cuisine_type, r.partner_tier
    HAVING COUNT(*) >= 30
),
scored_restaurants AS (
    SELECT
        rk.*,
        ROUND(
            ((rk.avg_customer_rating / 5.0) * 50.0)
            + ((rk.sla_compliance_pct / 100.0) * 35.0)
            + (MIN(1.0, MAX(0.0, 1.0 - ((rk.avg_delivery_time_min - 20.0) / 40.0))) * 15.0),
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
LIMIT 10;

-- [QUERY: five_restaurant_verification]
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

-- [QUERY: delay_causes_summary]
SELECT
    delay_cause,
    COUNT(*) AS delayed_orders,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_share_of_delays,
    ROUND(AVG(delay_minutes), 2) AS avg_delay_minutes,
    ROUND(AVG(delivery_time_min), 2) AS avg_total_delivery_min,
    SUM(is_extreme_delay) AS extreme_delay_orders,
    ROUND(AVG(customer_rating), 2) AS avg_customer_rating
FROM fact_delivery_orders
WHERE order_status = 'Delayed'
GROUP BY delay_cause
ORDER BY delayed_orders DESC;

-- [QUERY: all_restaurants_scorecard]
SELECT
    restaurant_id,
    restaurant_name,
    completed_orders,
    rated_orders,
    avg_delivery_time_min,
    avg_customer_rating,
    sla_compliance_pct,
    ROUND(
        ((avg_customer_rating / 5.0) * 50.0)
        + ((sla_compliance_pct / 100.0) * 35.0)
        + (MIN(1.0, MAX(0.0, 1.0 - ((avg_delivery_time_min - 20.0) / 40.0))) * 15.0),
        2
    ) AS performance_score
FROM vw_restaurant_performance
ORDER BY restaurant_id ASC;
