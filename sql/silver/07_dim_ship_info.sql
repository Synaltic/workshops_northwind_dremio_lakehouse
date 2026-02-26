-- ================================================================
-- Silver — dim_ship_info
-- Dimension Informations d'expédition (destinations uniques)
-- Source : nessie.bronze.orders
-- ================================================================

CREATE VIEW nessie.silver.dim_ship_info AT BRANCH main AS
SELECT
  ROW_NUMBER() OVER (ORDER BY ship_name, ship_address, ship_city) as shipinfo_key,
  ship_name,
  ship_address,
  ship_city,
  ship_region,
  ship_postal_code,
  ship_country
FROM (
  SELECT DISTINCT
    COALESCE(ship_name,    'Unknown') as ship_name,
    COALESCE(ship_address, 'Unknown') as ship_address,
    COALESCE(ship_city,    'Unknown') as ship_city,
    ship_region,
    ship_postal_code,
    COALESCE(ship_country, 'Unknown') as ship_country
  FROM nessie.bronze.orders AT BRANCH main
)
