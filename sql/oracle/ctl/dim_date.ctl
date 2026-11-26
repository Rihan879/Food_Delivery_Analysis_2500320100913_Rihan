-- SQL*Loader: sqlldr userid=USER/PWD@SERVICE control=sql/oracle/ctl/dim_date.ctl log=dim_date.log
OPTIONS (SKIP=1)
LOAD DATA
INFILE 'data/processed/dim_date.csv'
APPEND INTO TABLE dim_date
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
TRAILING NULLCOLS
(
  date_key,
  full_date DATE "YYYY-MM-DD",
  year,
  quarter,
  month_num,
  month_name,
  year_month,
  week_of_year,
  day_of_month,
  day_of_week,
  day_name,
  is_weekend
)
