-- SQL*Loader: sqlldr userid=USER/PWD@SERVICE control=sql/oracle/ctl/fact_delivery_orders.ctl log=fact_delivery_orders.log
OPTIONS (SKIP=1)
LOAD DATA
INFILE 'data/processed/fact_food_delivery_orders.csv'
APPEND INTO TABLE fact_delivery_orders
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
TRAILING NULLCOLS
(
  order_sk,
  order_id,
  date_key,
  restaurant_id,
  customer_id,
  partner_id,
  order_timestamp TIMESTAMP "YYYY-MM-DD HH24:MI:SS" NULLIF order_timestamp=BLANKS,
  delivered_timestamp TIMESTAMP "YYYY-MM-DD HH24:MI:SS" NULLIF delivered_timestamp=BLANKS,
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
