-- ================================================================
-- Analytics — Requêtes Northwind
-- Espace Dremio : northwind / Dossier : analytics
-- ================================================================
-- Prérequis :
--   1. Créer l'espace "northwind" dans Dremio UI
--      (Spaces → + Add Space → "northwind")
--   2. Créer le dossier "analytics" dans l'espace northwind
--      (ouvrir northwind → + New Folder → "analytics")
--   3. Exécuter les CREATE VDS ci-dessous dans l'ordre
-- ================================================================

-- ================================================================
-- 1. Top produits par revenu (toutes périodes)
-- ================================================================
CREATE VDS northwind.analytics.top_products AS
SELECT
  product_name,
  category_name,
  SUM(net_amount)          AS revenue,
  SUM(quantity_ordered)    AS units_sold,
  COUNT(DISTINCT order_id) AS order_count
FROM nessie.silver.obt_sales AT BRANCH main
GROUP BY product_name, category_name
ORDER BY revenue DESC;

-- ================================================================
-- 2. Remises par catégorie
-- ================================================================
CREATE VDS northwind.analytics.discounts_by_category AS
SELECT
  category_name,
  discount_bucket,
  COUNT(*)             AS line_count,
  SUM(net_amount)      AS revenue,
  AVG(discount_rate)   AS avg_discount,
  SUM(discount_amount) AS total_discount_given
FROM nessie.silver.obt_sales AT BRANCH main
GROUP BY category_name, discount_bucket
ORDER BY category_name, discount_bucket;

-- ================================================================
-- 3. Performance trimestrielle par pays
-- ================================================================
CREATE VDS northwind.analytics.quarterly_performance_by_country AS
SELECT
  order_year,
  order_quarter,
  customer_country,
  COUNT(DISTINCT customer_id) AS unique_customers,
  COUNT(DISTINCT order_id)    AS total_orders,
  SUM(net_amount)             AS revenue,
  AVG(profit_margin_pct)      AS avg_margin
FROM nessie.silver.obt_sales AT BRANCH main
GROUP BY order_year, order_quarter, customer_country
ORDER BY order_year DESC, order_quarter DESC, revenue DESC;

-- ================================================================
-- 4. Analyse RFM (Récence / Fréquence / Montant)
-- ================================================================
CREATE VDS northwind.analytics.customer_rfm AS
SELECT
  customer_company,
  customer_country,
  MAX(order_date)                         AS last_order_date,
  COUNT(DISTINCT order_id)                AS frequency,
  SUM(net_amount)                         AS monetary_value,
  DATEDIFF(CURRENT_DATE, MAX(order_date)) AS recency_days
FROM nessie.silver.obt_sales AT BRANCH main
GROUP BY customer_company, customer_country
ORDER BY monetary_value DESC;

-- ================================================================
-- 5. Taux de livraison à temps par transporteur
-- ================================================================
CREATE VDS northwind.analytics.on_time_delivery_by_shipper AS
SELECT
  shipper_company,
  COUNT(DISTINCT order_id)                                      AS total_shipments,
  SUM(CASE WHEN delivery_status = 'On Time' THEN 1 ELSE 0 END) AS on_time,
  SUM(CASE WHEN delivery_status = 'Late'    THEN 1 ELSE 0 END) AS late,
  SUM(CASE WHEN delivery_status = 'On Time' THEN 1.0 ELSE 0 END)
    / COUNT(DISTINCT order_id) * 100                           AS on_time_rate_pct,
  AVG(actual_lead_time_days)                                    AS avg_days_to_ship
FROM nessie.silver.obt_sales AT BRANCH main
WHERE delivery_status != 'Not Shipped'
GROUP BY shipper_company
ORDER BY on_time_rate_pct DESC;

-- ================================================================
-- 6. Évolution mensuelle du revenu
-- ================================================================
CREATE VDS northwind.analytics.monthly_revenue_trend AS
SELECT
  order_year,
  order_month,
  SUM(net_amount)             AS net_revenue,
  SUM(quantity_ordered)       AS units_sold,
  COUNT(DISTINCT order_id)    AS order_count,
  COUNT(DISTINCT customer_id) AS active_customers
FROM nessie.silver.obt_sales AT BRANCH main
GROUP BY order_year, order_month
ORDER BY order_year, order_month;

-- ================================================================
-- 7. Produits à réapprovisionner
-- ================================================================
CREATE VDS northwind.analytics.reorder_alerts AS
SELECT
  product_name,
  category_name,
  supplier_company,
  MAX(units_in_stock)   AS current_stock,
  MAX(reorder_level)    AS reorder_level,
  MAX(units_on_order)   AS on_order,
  SUM(quantity_ordered) AS total_sold
FROM nessie.silver.obt_sales AT BRANCH main
WHERE product_stock_status IN ('Out of Stock', 'Low Stock')
GROUP BY product_name, category_name, supplier_company
ORDER BY current_stock ASC;

-- ================================================================
-- 8. Classement des employés
-- RANK() sur un agrégat nécessite une sous-requête :
-- on agrège d'abord, puis on applique la window function sur le résultat
-- ================================================================
CREATE VDS northwind.analytics.employee_ranking AS
SELECT
  employee_full_name,
  employee_title,
  order_year,
  orders_closed,
  total_revenue,
  avg_margin_pct,
  RANK() OVER (PARTITION BY order_year ORDER BY total_revenue DESC) AS yearly_rank
FROM (
  SELECT
    employee_full_name,
    employee_title,
    order_year,
    COUNT(DISTINCT order_id) AS orders_closed,
    SUM(net_amount)          AS total_revenue,
    AVG(profit_margin_pct)   AS avg_margin_pct
  FROM nessie.silver.obt_sales AT BRANCH main
  GROUP BY employee_full_name, employee_title, order_year
)
ORDER BY order_year DESC, total_revenue DESC;

-- ================================================================
-- 9. Heatmap revenus par pays et catégorie
-- ================================================================
CREATE VDS northwind.analytics.revenue_heatmap AS
SELECT
  customer_country,
  category_name,
  SUM(net_amount)          AS revenue,
  COUNT(DISTINCT order_id) AS orders
FROM nessie.silver.obt_sales AT BRANCH main
GROUP BY customer_country, category_name
ORDER BY revenue DESC;

-- ================================================================
-- 10. Vérification qualité — cohérence Bronze → Silver → OBT
-- Les trois comptages doivent être identiques : 2 155
-- ================================================================
CREATE VDS northwind.analytics.quality_checks AS
SELECT 'bronze.order_details' AS source, COUNT(*) AS row_count
FROM nessie.bronze.order_details AT BRANCH main
UNION ALL
SELECT 'silver.fact_orders',             COUNT(*)
FROM nessie.silver.fact_orders AT BRANCH main
UNION ALL
SELECT 'silver.obt_sales',               COUNT(*)
FROM nessie.silver.obt_sales AT BRANCH main;
