-- SQL*Loader: sqlldr userid=USER/PWD@SERVICE control=sql/oracle/ctl/dim_delivery_partners.ctl log=dim_delivery_partners.log
OPTIONS (SKIP=1)
LOAD DATA
INFILE 'data/processed/dim_delivery_partners.csv'
APPEND INTO TABLE dim_delivery_partners
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
TRAILING NULLCOLS
(
  partner_id,
  partner_name,
  vehicle_type,
  experience_months,
  partner_base_city
)
