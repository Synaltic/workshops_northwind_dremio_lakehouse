-- ================================================================
-- Silver — dim_date
-- Dimension Date (pré-remplie 1996-2030, ~12 784 lignes)
-- Source : générée via cross-join sur nessie.bronze.orders
-- ================================================================
-- Corrections :
--   1. ORDER BY (SELECT NULL) remplacé par ORDER BY o1.order_id, o2.order_id
--      → Dremio n'accepte pas les scalaires subquery dans les window functions
--   2. Colonnes year/month/day/week/quarter renommées en year_num/month_num/...
--      → Ces identifiants sont des mots réservés SQL dans Dremio
-- ================================================================

CREATE VIEW nessie.silver.dim_date AT BRANCH main AS
WITH date_spine AS (
  SELECT
    DATE_ADD(DATE '1996-01-01', pos - 1) AS full_date
  FROM (
    SELECT pos
    FROM (
      SELECT ROW_NUMBER() OVER (ORDER BY o1.order_id, o2.order_id) AS pos
      FROM nessie.bronze.orders AT BRANCH main AS o1
      CROSS JOIN nessie.bronze.orders AT BRANCH main AS o2
    )
    WHERE pos <= 12784
  )
)
SELECT
  CAST(TO_CHAR(full_date, 'YYYYMMDD') AS INTEGER) AS date_key,
  full_date,
  EXTRACT(YEAR    FROM full_date) AS year_num,
  EXTRACT(QUARTER FROM full_date) AS quarter_num,
  EXTRACT(MONTH   FROM full_date) AS month_num,
  EXTRACT(WEEK    FROM full_date) AS week_num,
  EXTRACT(DAY     FROM full_date) AS day_of_month,
  EXTRACT(DOW     FROM full_date) AS day_of_week,
  TO_CHAR(full_date, 'Day')       AS day_name,
  TO_CHAR(full_date, 'Month')     AS month_name,
  CASE
    WHEN EXTRACT(DOW FROM full_date) IN (0, 6) THEN TRUE
    ELSE FALSE
  END AS is_weekend,
  CASE
    WHEN EXTRACT(MONTH FROM full_date) IN (12, 1, 2) THEN 'Winter'
    WHEN EXTRACT(MONTH FROM full_date) IN (3, 4, 5)  THEN 'Spring'
    WHEN EXTRACT(MONTH FROM full_date) IN (6, 7, 8)  THEN 'Summer'
    ELSE 'Fall'
  END AS season
FROM date_spine
