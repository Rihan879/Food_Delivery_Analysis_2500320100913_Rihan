-- =============================================================================
-- Project 19: Food Delivery Analysis
-- Script 04: Power BI Reporting Views & PL/SQL SLA Alert Procedure
-- Author: Rihan | Roll No.: 2500320100913 | Section: CSE 24
-- Target RDBMS: Oracle Database 19c / 21c
-- =============================================================================

-- -----------------------------------------------------------------------------
-- View 1: Restaurant Performance Scorecard (Ready for Power BI DirectQuery/Import)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_restaurant_scorecard AS
WITH base_stats AS (
    SELECT
        r.restaurant_id,
        r.restaurant_name,
        r.city,
        r.zone,
        r.cuisine_type,
        r.price_tier,
        r.partner_tier,
        COUNT(*) AS total_orders,
        SUM(CASE WHEN f.order_status IN ('Delivered', 'Delayed') THEN 1 ELSE 0 END) AS completed_orders,
        SUM(CASE WHEN f.order_status = 'Cancelled' THEN 1 ELSE 0 END) AS cancelled_orders,
        COUNT(CASE WHEN f.order_status IN ('Delivered', 'Delayed') THEN f.customer_rating END) AS rated_orders,
        SUM(CASE WHEN f.order_status IN ('Delivered', 'Delayed') THEN f.has_missing_rating ELSE 0 END) AS missing_rating_orders,
        SUM(CASE WHEN f.order_status IN ('Delivered', 'Delayed') AND f.is_sla_breached = 0 THEN 1 ELSE 0 END) AS on_time_orders,
        SUM(CASE WHEN f.order_status IN ('Delivered', 'Delayed') THEN f.is_sla_breached ELSE 0 END) AS delayed_orders,
        SUM(CASE WHEN f.order_status IN ('Delivered', 'Delayed') THEN f.is_extreme_delay ELSE 0 END) AS extreme_delay_orders,
        ROUND(AVG(CASE WHEN f.order_status IN ('Delivered', 'Delayed') THEN f.delivery_time_min END), 2) AS avg_delivery_time_min,
        ROUND(AVG(CASE WHEN f.order_status IN ('Delivered', 'Delayed') THEN f.prep_time_min END), 2) AS avg_prep_time_min,
        ROUND(AVG(CASE WHEN f.order_status IN ('Delivered', 'Delayed') THEN f.transit_time_min END), 2) AS avg_transit_time_min,
        ROUND(AVG(CASE WHEN f.order_status IN ('Delivered', 'Delayed') THEN f.customer_rating END), 2) AS avg_customer_rating,
        ROUND(AVG(CASE WHEN f.order_status IN ('Delivered', 'Delayed') THEN f.delivery_rating END), 2) AS avg_delivery_rating,
        ROUND(100.0 * SUM(CASE WHEN f.order_status IN ('Delivered', 'Delayed') AND f.is_sla_breached = 0 THEN 1 ELSE 0 END) /
              NULLIF(SUM(CASE WHEN f.order_status IN ('Delivered', 'Delayed') THEN 1 ELSE 0 END), 0), 2) AS sla_compliance_pct,
        ROUND(SUM(CASE WHEN f.order_status IN ('Delivered', 'Delayed') THEN f.net_amount_inr ELSE 0 END), 2) AS total_revenue_inr
    FROM fact_delivery_orders f
    JOIN dim_restaurants r ON f.restaurant_id = r.restaurant_id
    GROUP BY r.restaurant_id, r.restaurant_name, r.city, r.zone, r.cuisine_type, r.price_tier, r.partner_tier
)
SELECT
    bs.*,
    ROUND(
        ((bs.avg_customer_rating / 5.0) * 50.0)
        + ((bs.sla_compliance_pct / 100.0) * 35.0)
        + (LEAST(1.0, GREATEST(0.0, 1.0 - ((bs.avg_delivery_time_min - 20.0) / 40.0))) * 15.0),
        2
    ) AS performance_score,
    DENSE_RANK() OVER (
        ORDER BY
            ROUND(
                ((bs.avg_customer_rating / 5.0) * 50.0)
                + ((bs.sla_compliance_pct / 100.0) * 35.0)
                + (LEAST(1.0, GREATEST(0.0, 1.0 - ((bs.avg_delivery_time_min - 20.0) / 40.0))) * 15.0),
                2
            ) DESC,
            bs.avg_customer_rating DESC,
            bs.sla_compliance_pct DESC
    ) AS overall_rank
FROM base_stats bs;


-- -----------------------------------------------------------------------------
-- View 2: Delay Causes Summary View
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_delay_cause_summary AS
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
GROUP BY delay_cause;


-- -----------------------------------------------------------------------------
-- View 3: Monthly City Operational Trend
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_monthly_city_trend AS
SELECT
    d.year_month,
    r.city,
    COUNT(*) AS completed_orders,
    ROUND(AVG(f.delivery_time_min), 2) AS avg_delivery_time_min,
    ROUND(AVG(f.customer_rating), 2) AS avg_customer_rating,
    ROUND(100.0 * SUM(CASE WHEN f.is_sla_breached = 0 THEN 1 ELSE 0 END) / COUNT(*), 2) AS sla_compliance_pct,
    ROUND(SUM(f.net_amount_inr), 2) AS total_revenue_inr
FROM fact_delivery_orders f
JOIN dim_restaurants r ON f.restaurant_id = r.restaurant_id
JOIN dim_date d ON f.date_key = d.date_key
WHERE f.order_status IN ('Delivered', 'Delayed')
GROUP BY d.year_month, r.city;


-- -----------------------------------------------------------------------------
-- PL/SQL Procedure: Automated Restaurant SLA Breach Audit
-- Flags restaurants below target SLA compliance or exceeding delivery time cap
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_check_restaurant_sla_alerts (
    p_min_sla_pct  IN NUMBER DEFAULT 70.0,
    p_max_avg_time IN NUMBER DEFAULT 40.0
) AS
    v_alert_count NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('=== Food Delivery SLA Alert Report ===');
    DBMS_OUTPUT.PUT_LINE('Thresholds: Min SLA = ' || p_min_sla_pct || '% | Max Avg Time = ' || p_max_avg_time || ' min');
    DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------------');

    FOR rec IN (
        SELECT
            restaurant_id,
            restaurant_name,
            city,
            completed_orders,
            avg_delivery_time_min,
            avg_customer_rating,
            sla_compliance_pct
        FROM vw_restaurant_scorecard
        WHERE sla_compliance_pct < p_min_sla_pct
           OR avg_delivery_time_min > p_max_avg_time
        ORDER BY sla_compliance_pct ASC, avg_delivery_time_min DESC
    ) LOOP
        v_alert_count := v_alert_count + 1;
        DBMS_OUTPUT.PUT_LINE(
            'ALERT #' || v_alert_count || ' | ' || rec.restaurant_id || ' - ' || rec.restaurant_name ||
            ' (' || rec.city || ') | SLA: ' || rec.sla_compliance_pct || '% | Avg Time: ' ||
            rec.avg_delivery_time_min || ' min | Rating: ' || rec.avg_customer_rating
        );
    END LOOP;

    IF v_alert_count = 0 THEN
        DBMS_OUTPUT.PUT_LINE('All restaurants meet SLA and delivery time thresholds.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Total Flagged Restaurants: ' || v_alert_count);
    END IF;
END sp_check_restaurant_sla_alerts;
/

-- Example execution in SQL*Plus / SQL Developer:
-- SET SERVEROUTPUT ON;
-- EXEC sp_check_restaurant_sla_alerts(70.0, 40.0);
