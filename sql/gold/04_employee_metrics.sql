-- ================================================================
-- Gold — employee_metrics
-- Tableau de bord RH — Performance des commerciaux
-- Source : nessie.silver.obt_sales
-- ================================================================

CREATE VIEW nessie.gold.employee_metrics AT BRANCH main AS
SELECT
  employee_id,
  employee_full_name,
  employee_title,
  employee_city,
  employee_country,
  AVG(employee_tenure_years)                                                  as avg_tenure_years,
  order_year,
  order_quarter,
  COUNT(DISTINCT order_id)                                                    as orders_handled,
  COUNT(*)                                                                    as line_items_handled,
  COUNT(DISTINCT customer_id)                                                 as unique_customers_served,
  SUM(net_amount)                                                             as total_sales,
  SUM(estimated_profit)                                                       as total_profit_generated,
  AVG(net_amount)                                                             as avg_line_value,
  SUM(net_amount) / NULLIF(COUNT(DISTINCT order_id), 0)                       as avg_order_value,
  SUM(CASE WHEN delivery_status = 'On Time' THEN 1 ELSE 0 END) * 100.0
    / COUNT(*)                                                                as on_time_delivery_rate,
  SUM(CASE WHEN delivery_status = 'Late'    THEN 1 ELSE 0 END)               as late_deliveries,
  AVG(actual_lead_time_days)                                                  as avg_processing_time_days,
  RANK() OVER (
    PARTITION BY order_year, order_quarter
    ORDER BY SUM(net_amount) DESC
  ) as quarterly_sales_rank
FROM nessie.silver.obt_sales AT BRANCH main
GROUP BY employee_id, employee_full_name, employee_title, employee_city, employee_country, order_year, order_quarter
ORDER BY order_year DESC, order_quarter DESC, total_sales DESC
