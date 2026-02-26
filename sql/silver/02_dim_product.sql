-- ================================================================
-- Silver — dim_product
-- Dimension Produit avec dénormalisation catégorie + SCD Type 2
-- Source : nessie.bronze.products, nessie.bronze.categories
-- ================================================================

CREATE VIEW nessie.silver.dim_product AT BRANCH main AS
SELECT
  ROW_NUMBER() OVER (ORDER BY p.product_id) as product_key,
  p.product_id,
  p.product_name,
  p.quantity_per_unit,
  p.unit_price as list_price,
  p.units_in_stock,
  p.units_on_order,
  p.reorder_level,
  p.discontinued,
  CASE
    WHEN p.discontinued = 1 THEN 'Discontinued'
    WHEN p.units_in_stock = 0 THEN 'Out of Stock'
    WHEN p.units_in_stock <= p.reorder_level THEN 'Low Stock'
    ELSE 'In Stock'
  END as stock_status,
  c.category_id,
  c.category_name,
  c.description as category_description,
  p.supplier_id,
  CURRENT_TIMESTAMP as valid_from,
  CAST(NULL AS TIMESTAMP) as valid_to,
  TRUE as is_current
FROM nessie.bronze.products AT BRANCH main AS p
LEFT JOIN nessie.bronze.categories AT BRANCH main AS c
  ON p.category_id = c.category_id
