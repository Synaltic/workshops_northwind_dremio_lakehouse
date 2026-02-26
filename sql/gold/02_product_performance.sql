-- ================================================================
-- Gold — product_performance
-- Analyse de performance par produit et catégorie
-- Source : nessie.silver.obt_sales
-- ================================================================

CREATE VIEW nessie.gold.product_performance AT BRANCH main AS
SELECT
  product_id,
  product_name,
  category_name,
  product_stock_status,
  units_in_stock,
  reorder_level,
  COUNT(DISTINCT order_id)                                  as times_ordered,
  SUM(quantity_ordered)                                     as total_quantity_sold,
  SUM(net_amount)                                           as total_revenue,
  SUM(estimated_profit)                                     as total_profit,
  AVG(product_unit_price)                                   as avg_selling_price,
  AVG(discount_rate)                                        as avg_discount_rate,
  AVG(profit_margin_pct)                                    as avg_margin_pct,
  SUM(has_discount)                                         as discounted_sales_count,
  SUM(has_discount) * 100.0 / COUNT(*)                      as discount_frequency_pct,
  MIN(order_date)                                           as first_sale_date,
  MAX(order_date)                                           as last_sale_date,
  RANK() OVER (PARTITION BY category_name ORDER BY SUM(net_amount) DESC) as rank_in_category,
  RANK() OVER (ORDER BY SUM(net_amount) DESC)               as rank_overall
FROM nessie.silver.obt_sales AT BRANCH main
GROUP BY product_id, product_name, category_name, product_stock_status, units_in_stock, reorder_level
ORDER BY total_revenue DESC
