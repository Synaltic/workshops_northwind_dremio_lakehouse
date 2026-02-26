-- ================================================================
-- Gold — inventory_status
-- Analyse des stocks et alertes de réapprovisionnement
-- Source : nessie.silver.obt_sales
-- ================================================================

CREATE VIEW nessie.gold.inventory_status AT BRANCH main AS
SELECT
  product_id,
  product_name,
  category_name,
  supplier_company,
  supplier_country,
  MAX(units_in_stock)       as current_stock,
  MAX(units_on_order)       as stock_on_order,
  MAX(reorder_level)        as reorder_level,
  MAX(product_stock_status) as product_stock_status,
  SUM(CASE
    WHEN order_date >= CURRENT_DATE - INTERVAL '30' DAY
    THEN quantity_ordered ELSE 0
  END) as units_sold_last_30d,
  SUM(CASE
    WHEN order_date >= CURRENT_DATE - INTERVAL '30' DAY
    THEN quantity_ordered ELSE 0
  END) / 30.0 as avg_daily_demand,
  CASE
    WHEN SUM(CASE
           WHEN order_date >= CURRENT_DATE - INTERVAL '30' DAY
           THEN quantity_ordered ELSE 0 END) > 0
    THEN MAX(units_in_stock) / (
           SUM(CASE
                 WHEN order_date >= CURRENT_DATE - INTERVAL '30' DAY
                 THEN quantity_ordered ELSE 0 END) / 30.0)
    ELSE 999
  END as days_of_stock_remaining,
  CASE
    WHEN MAX(units_in_stock) = 0                          THEN 'CRITICAL - Out of Stock'
    WHEN MAX(units_in_stock) <= MAX(reorder_level)        THEN 'WARNING - Reorder Now'
    WHEN MAX(units_in_stock) <= MAX(reorder_level) * 1.5  THEN 'CAUTION - Monitor'
    ELSE 'OK'
  END as stock_alert
FROM nessie.silver.obt_sales AT BRANCH main
GROUP BY product_id, product_name, category_name, supplier_company, supplier_country
HAVING SUM(CASE
  WHEN order_date >= CURRENT_DATE - INTERVAL '30' DAY
  THEN quantity_ordered ELSE 0 END) > 0
ORDER BY days_of_stock_remaining ASC
