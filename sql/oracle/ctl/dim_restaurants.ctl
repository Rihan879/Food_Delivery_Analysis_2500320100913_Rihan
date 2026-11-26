-- SQL*Loader: sqlldr userid=USER/PWD@SERVICE control=sql/oracle/ctl/dim_restaurants.ctl log=dim_restaurants.log
OPTIONS (SKIP=1)
LOAD DATA
INFILE 'data/processed/dim_restaurants.csv'
APPEND INTO TABLE dim_restaurants
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
TRAILING NULLCOLS
(
  restaurant_id,
  restaurant_name,
  city,
  zone,
  cuisine_type,
  price_tier,
  partner_tier,
  is_active
)
