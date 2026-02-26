-- ================================================================
-- Silver — dim_employee
-- Dimension Employé avec SCD Type 2
-- Source : nessie.bronze.employees
-- ================================================================

CREATE VIEW nessie.silver.dim_employee AT BRANCH main AS
SELECT
  ROW_NUMBER() OVER (ORDER BY employee_id) as employee_key,
  employee_id,
  last_name,
  first_name,
  first_name || ' ' || last_name as full_name,
  title,
  title_of_courtesy,
  birth_date,
  hire_date,
  address,
  city,
  region,
  postal_code,
  country,
  home_phone,
  extension,
  reports_to,
  CURRENT_TIMESTAMP as valid_from,
  CAST(NULL AS TIMESTAMP) as valid_to,
  TRUE as is_current
FROM nessie.bronze.employees AT BRANCH main
