-- ================================================================
-- Silver — dim_supplier
-- Dimension Fournisseur
-- Source : nessie.bronze.suppliers
-- ================================================================

CREATE VIEW nessie.silver.dim_supplier AT BRANCH main AS
SELECT
  ROW_NUMBER() OVER (ORDER BY supplier_id) as supplier_key,
  supplier_id,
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
  homepage
FROM nessie.bronze.suppliers AT BRANCH main
