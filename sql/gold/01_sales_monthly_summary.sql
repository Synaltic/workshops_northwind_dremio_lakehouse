-- ================================================================
-- Gold — sales_monthly_summary
-- Vue synthétique des ventes par mois
-- Source : nessie.silver.obt_sales
-- ================================================================

CREATE FOLDER IF NOT EXISTS nessie.gold AT BRANCH main;

CREATE VIEW nessie.gold.sales_monthly_summary AT BRANCH main AS
SELECT
  order_year,
  order_quarter,
  order_month,
  TO_CHAR(
    TO_DATE(CAST(order_year AS VARCHAR) || '-' || CAST(order_month AS VARCHAR) || '-01', 'YYYY-MM-DD'),
    'Mon YYYY'
  ) as month_label,
  COUNT(DISTINCT order_id)                                          as total_orders,
  COUNT(*)                                                          as total_line_items,
  SUM(quantity_ordered)                                             as total_units_sold,
  SUM(gross_amount)                                                 as gross_revenue,
  SUM(discount_amount)                                              as total_discounts,
  SUM(net_amount)                                                   as net_revenue,
  SUM(freight_cost)                                                 as total_freight,
  SUM(estimated_profit)                                             as estimated_profit,
  AVG(net_amount)                                                   as avg_line_value,
  SUM(net_amount) / NULLIF(COUNT(DISTINCT order_id), 0)             as avg_order_value,
  AVG(profit_margin_pct)                                            as avg_profit_margin,
  COUNT(DISTINCT customer_id)                                       as unique_customers,
  COUNT(DISTINCT product_id)                                        as unique_products_sold
FROM nessie.silver.obt_sales AT BRANCH main
GROUP BY order_year, order_quarter, order_month
ORDER BY order_year DESC, order_month DESC
