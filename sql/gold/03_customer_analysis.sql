-- ================================================================
-- Gold — customer_analysis
-- Segmentation RFM et lifetime value des clients
-- Source : nessie.silver.obt_sales
-- ================================================================

CREATE VIEW nessie.gold.customer_analysis AT BRANCH main AS
SELECT
  customer_id,
  customer_company,
  customer_country,
  customer_city,
  COUNT(DISTINCT order_id)                                          as total_orders,
  COUNT(*)                                                          as total_line_items,
  SUM(quantity_ordered)                                             as total_units_purchased,
  SUM(net_amount)                                                   as lifetime_value,
  AVG(net_amount)                                                   as avg_line_value,
  SUM(net_amount) / NULLIF(COUNT(DISTINCT order_id), 0)             as avg_order_value,
  MIN(order_date)                                                   as first_order_date,
  MAX(order_date)                                                   as last_order_date,
  DATEDIFF(MAX(order_date), MIN(order_date))                        as customer_lifespan_days,
  CASE
    WHEN COUNT(DISTINCT order_id) >= 10 THEN 'VIP (10+ orders)'
    WHEN COUNT(DISTINCT order_id) >= 5  THEN 'Regular (5-9 orders)'
    WHEN COUNT(DISTINCT order_id) >= 2  THEN 'Occasional (2-4 orders)'
    ELSE 'One-time'
  END as customer_segment,
  DATEDIFF(CURRENT_DATE, MAX(order_date))                           as days_since_last_order,
  CASE
    WHEN DATEDIFF(CURRENT_DATE, MAX(order_date)) <= 90  THEN 'Active'
    WHEN DATEDIFF(CURRENT_DATE, MAX(order_date)) <= 180 THEN 'At Risk'
    ELSE 'Inactive'
  END as recency_status,
  COUNT(DISTINCT category_name)                                     as categories_purchased
FROM nessie.silver.obt_sales AT BRANCH main
GROUP BY customer_id, customer_company, customer_country, customer_city
ORDER BY lifetime_value DESC
