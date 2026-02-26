-- ================================================================
-- Silver — dim_shipper
-- Dimension Transporteur
-- Source : nessie.bronze.shippers
-- ================================================================

CREATE VIEW nessie.silver.dim_shipper AT BRANCH main AS
SELECT
  ROW_NUMBER() OVER (ORDER BY shipper_id) as shipper_key,
  shipper_id,
  company_name,
  phone
FROM nessie.bronze.shippers AT BRANCH main
