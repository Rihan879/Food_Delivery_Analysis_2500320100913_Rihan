-- =============================================================================
-- Project 19: Food Delivery Analysis
-- Script 01: Oracle Star-Schema DDL (Tables, Constraints, Indexes)
-- Author: Rihan | Roll No.: 2500320100913 | Section: CSE 24
-- Target RDBMS: Oracle Database 19c / 21c
-- =============================================================================

-- Safe drop block for re-runnable deployments
BEGIN
    FOR t IN (
        SELECT table_name FROM user_tables
        WHERE table_name IN (
            'FACT_DELIVERY_ORDERS', 'DIM_RESTAURANTS', 'DIM_CUSTOMERS',
            'DIM_DELIVERY_PARTNERS', 'DIM_DATE', 'STG_FOOD_DELIVERY_RAW'
        )
    ) LOOP
        EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' CASCADE CONSTRAINTS PURGE';
    END LOOP;
END;
/

-- -----------------------------------------------------------------------------
-- 1. Dimension: Restaurants
-- -----------------------------------------------------------------------------
CREATE TABLE dim_restaurants (
    restaurant_id    VARCHAR2(12)  NOT NULL,
    restaurant_name  VARCHAR2(120) NOT NULL,
    city             VARCHAR2(40)  NOT NULL,
    zone             VARCHAR2(60)  NOT NULL,
    cuisine_type     VARCHAR2(50)  NOT NULL,
    price_tier       VARCHAR2(20)  NOT NULL,
    partner_tier     VARCHAR2(20)  NOT NULL,
    is_active        NUMBER(1)     DEFAULT 1 NOT NULL,
    CONSTRAINT pk_dim_restaurants PRIMARY KEY (restaurant_id),
    CONSTRAINT chk_rest_tier CHECK (partner_tier IN ('Gold', 'Silver', 'Standard')),
    CONSTRAINT chk_rest_active CHECK (is_active IN (0, 1))
);

-- -----------------------------------------------------------------------------
-- 2. Dimension: Customers
-- -----------------------------------------------------------------------------
CREATE TABLE dim_customers (
    customer_id       VARCHAR2(15) NOT NULL,
    customer_segment  VARCHAR2(30) NOT NULL,
    city              VARCHAR2(40) NOT NULL,
    membership_flag   VARCHAR2(20) NOT NULL,
    CONSTRAINT pk_dim_customers PRIMARY KEY (customer_id)
);

-- -----------------------------------------------------------------------------
-- 3. Dimension: Delivery Partners
-- -----------------------------------------------------------------------------
CREATE TABLE dim_delivery_partners (
    partner_id         VARCHAR2(15) NOT NULL,
    partner_name       VARCHAR2(80) NOT NULL,
    vehicle_type       VARCHAR2(25) NOT NULL,
    experience_months  NUMBER(4)    NOT NULL,
    partner_base_city  VARCHAR2(40) NOT NULL,
    CONSTRAINT pk_dim_partners PRIMARY KEY (partner_id),
    CONSTRAINT chk_partner_exp CHECK (experience_months >= 0)
);

-- -----------------------------------------------------------------------------
-- 4. Dimension: Calendar Date
-- -----------------------------------------------------------------------------
CREATE TABLE dim_date (
    date_key      NUMBER(8)    NOT NULL,
    full_date     DATE         NOT NULL,
    year          NUMBER(4)    NOT NULL,
    quarter       VARCHAR2(4)  NOT NULL,
    month_num     NUMBER(2)    NOT NULL,
    month_name    VARCHAR2(10) NOT NULL,
    year_month    VARCHAR2(7)  NOT NULL,
    week_of_year  NUMBER(2)    NOT NULL,
    day_of_month  NUMBER(2)    NOT NULL,
    day_of_week   NUMBER(1)    NOT NULL,
    day_name      VARCHAR2(10) NOT NULL,
    is_weekend    NUMBER(1)    NOT NULL,
    CONSTRAINT pk_dim_date PRIMARY KEY (date_key),
    CONSTRAINT chk_date_weekend CHECK (is_weekend IN (0, 1))
);

-- -----------------------------------------------------------------------------
-- 5. Fact Table: Food Delivery Orders
-- -----------------------------------------------------------------------------
CREATE TABLE fact_delivery_orders (
    order_sk               NUMBER(10)    NOT NULL,
    order_id               VARCHAR2(20)  NOT NULL,
    date_key               NUMBER(8)     NOT NULL,
    restaurant_id          VARCHAR2(12)  NOT NULL,
    customer_id            VARCHAR2(15)  NOT NULL,
    partner_id             VARCHAR2(15)  NOT NULL,
    order_timestamp        TIMESTAMP     NOT NULL,
    delivered_timestamp    TIMESTAMP     NULL,
    order_hour             NUMBER(2)     NOT NULL,
    time_slot              VARCHAR2(30)  NOT NULL,
    order_status           VARCHAR2(20)  NOT NULL,
    distance_km            NUMBER(6, 2)  NOT NULL,
    prep_time_min          NUMBER(6, 1)  NULL,
    transit_time_min       NUMBER(6, 1)  NULL,
    delivery_time_min      NUMBER(6, 1)  NULL,
    promised_sla_min       NUMBER(4)     NOT NULL,
    delay_minutes          NUMBER(6, 1)  NULL,
    is_sla_breached        NUMBER(1)     DEFAULT 0 NOT NULL,
    is_extreme_delay       NUMBER(1)     DEFAULT 0 NOT NULL,
    delay_severity_band    VARCHAR2(30)  NOT NULL,
    delay_cause            VARCHAR2(40)  NOT NULL,
    weather_condition      VARCHAR2(20)  NOT NULL,
    traffic_density        VARCHAR2(20)  NOT NULL,
    order_amount_inr       NUMBER(10, 2) NOT NULL,
    discount_inr           NUMBER(10, 2) DEFAULT 0 NOT NULL,
    net_amount_inr         NUMBER(10, 2) NOT NULL,
    payment_mode           VARCHAR2(25)  NOT NULL,
    customer_rating        NUMBER(3, 1)  NULL,
    delivery_rating        NUMBER(3, 1)  NULL,
    has_missing_rating     NUMBER(1)     DEFAULT 0 NOT NULL,
    CONSTRAINT pk_fact_orders PRIMARY KEY (order_sk),
    CONSTRAINT uq_fact_order_id UNIQUE (order_id),
    CONSTRAINT fk_fact_date FOREIGN KEY (date_key) REFERENCES dim_date (date_key),
    CONSTRAINT fk_fact_rest FOREIGN KEY (restaurant_id) REFERENCES dim_restaurants (restaurant_id),
    CONSTRAINT fk_fact_cust FOREIGN KEY (customer_id) REFERENCES dim_customers (customer_id),
    CONSTRAINT fk_fact_partner FOREIGN KEY (partner_id) REFERENCES dim_delivery_partners (partner_id),
    CONSTRAINT chk_order_status CHECK (order_status IN ('Delivered', 'Delayed', 'Cancelled')),
    CONSTRAINT chk_delivery_time CHECK (
        delivery_time_min IS NULL OR (delivery_time_min BETWEEN 5.0 AND 240.0)
    ),
    CONSTRAINT chk_cust_rating CHECK (
        customer_rating IS NULL OR (customer_rating BETWEEN 1.0 AND 5.0)
    ),
    CONSTRAINT chk_deliv_rating CHECK (
        delivery_rating IS NULL OR (delivery_rating BETWEEN 1.0 AND 5.0)
    ),
    CONSTRAINT chk_flags CHECK (
        is_sla_breached IN (0, 1) AND is_extreme_delay IN (0, 1) AND has_missing_rating IN (0, 1)
    )
);

-- -----------------------------------------------------------------------------
-- 6. Staging Table (for Raw CSV Validation before ETL)
-- -----------------------------------------------------------------------------
CREATE TABLE stg_food_delivery_raw (
    order_id             VARCHAR2(40),
    order_timestamp      VARCHAR2(40),
    delivered_timestamp  VARCHAR2(40),
    restaurant_id        VARCHAR2(20),
    restaurant_name      VARCHAR2(150),
    city                 VARCHAR2(60),
    zone                 VARCHAR2(80),
    cuisine_type         VARCHAR2(60),
    customer_id          VARCHAR2(20),
    partner_id           VARCHAR2(20),
    order_status         VARCHAR2(30),
    distance_km          NUMBER(8, 2),
    prep_time_min        NUMBER(8, 2),
    transit_time_min     NUMBER(8, 2),
    delivery_time_min    NUMBER(8, 2),
    promised_sla_min     NUMBER(6),
    weather_condition    VARCHAR2(30),
    traffic_density      VARCHAR2(30),
    delay_cause          VARCHAR2(50),
    order_amount_inr     NUMBER(10, 2),
    discount_inr         NUMBER(10, 2),
    payment_mode         VARCHAR2(30),
    customer_rating      VARCHAR2(20),
    delivery_rating      VARCHAR2(20)
);

-- Analytical Indexes on Fact Table
CREATE INDEX idx_fact_rest_id     ON fact_delivery_orders (restaurant_id);
CREATE INDEX idx_fact_date_key    ON fact_delivery_orders (date_key);
CREATE INDEX idx_fact_status      ON fact_delivery_orders (order_status);
CREATE INDEX idx_fact_delay_cause ON fact_delivery_orders (delay_cause);
CREATE INDEX idx_fact_cust_id     ON fact_delivery_orders (customer_id);
