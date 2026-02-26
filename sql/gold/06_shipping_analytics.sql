-- ================================================================
-- Gold — shipping_analytics
-- Performance logistique et coûts d'expédition
-- Source : nessie.silver.obt_sales
-- ================================================================

CREATE VIEW nessie.gold.shipping_analytics AT BRANCH main AS
SELECT
  order_year,
  order_quarter,
  order_month,
  shipper_company,
  ship_country,
  ship_city,
  COUNT(DISTINCT order_id)                                                    as total_shipments,
  SUM(quantity_ordered)                                                       as total_units_shipped,
  SUM(freight_cost)                                                           as total_freight_cost,
  AVG(freight_cost)                                                           as avg_freight_per_order,
  SUM(freight_cost) / NULLIF(SUM(net_amount), 0) * 100                       as freight_cost_pct_of_revenue,
  SUM(CASE WHEN delivery_status = 'On Time'     THEN 1 ELSE 0 END)           as on_time_deliveries,
  SUM(CASE WHEN delivery_status = 'Late'        THEN 1 ELSE 0 END)           as late_deliveries,
  SUM(CASE WHEN delivery_status = 'Not Shipped' THEN 1 ELSE 0 END)           as pending_shipments,
  SUM(CASE WHEN delivery_status = 'On Time' THEN 1 ELSE 0 END) * 100.0
    / COUNT(*)                                                                as on_time_rate,
  AVG(actual_lead_time_days)                                                  as avg_shipping_days,
  AVG(delay_days)                                                             as avg_delay_days
FROM nessie.silver.obt_sales AT BRANCH main
GROUP BY order_year, order_quarter, order_month, shipper_company, ship_country, ship_city
ORDER BY order_year DESC, order_month DESC, total_freight_cost DESC
