-- SQL*Loader: sqlldr userid=USER/PWD@SERVICE control=sql/oracle/ctl/dim_customers.ctl log=dim_customers.log
OPTIONS (SKIP=1)
LOAD DATA
INFILE 'data/processed/dim_customers.csv'
APPEND INTO TABLE dim_customers
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
TRAILING NULLCOLS
(
  customer_id,
  customer_segment,
  city,
  membership_flag
)
