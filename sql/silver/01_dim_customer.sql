-- ================================================================
-- Silver — dim_customer
-- Dimension Client avec SCD Type 2
-- Source : nessie.bronze.customers
-- ================================================================

CREATE FOLDER IF NOT EXISTS nessie.silver AT BRANCH main;

CREATE VIEW nessie.silver.dim_customer AT BRANCH main AS
SELECT
  ROW_NUMBER() OVER (ORDER BY customer_id) as customer_key,
  customer_id,
  company_name,
  contact_name,
  contact_title,
  address,
  city,
  region,
  postal_code,
  country,
  phone,
  fax,
  CURRENT_TIMESTAMP as valid_from,
  CAST(NULL AS TIMESTAMP) as valid_to,
  TRUE as is_current
FROM nessie.bronze.customers AT BRANCH main
