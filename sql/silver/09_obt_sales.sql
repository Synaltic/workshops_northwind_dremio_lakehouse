-- ================================================================
-- Silver — obt_sales
-- One Big Table pour l'analyse des ventes Northwind
-- Grain : Ligne de commande — ~80 colonnes, 2 155 lignes
-- ================================================================
-- Activer les Reflections après création :
--   Raw Reflection → obt_sales_raw_reflection
--   Agg Reflection → obt_sales_agg_reflection
-- ================================================================

CREATE VIEW nessie.silver.obt_sales AT BRANCH main AS
SELECT
  -- Identifiants
  f.order_key,
  f.order_id,
  dc.customer_id,
  dp.product_id,
  de.employee_id,
  ds.supplier_id,
  dsh.shipper_id,

  -- Temporel
  f.order_date,
  f.required_date,
  f.shipped_date,
  dd_order.year_num    as order_year,
  dd_order.quarter_num as order_quarter,
  dd_order.month_num   as order_month,
  dd_order.week_num    as order_week,
  dd_order.day_of_month as order_day,
  dd_order.day_name    as order_day_name,
  dd_order.is_weekend  as order_is_weekend,
  dd_order.season      as order_season,

  DATEDIFF(f.required_date, f.order_date)   as required_lead_time_days,
  DATEDIFF(f.shipped_date,  f.order_date)   as actual_lead_time_days,
  DATEDIFF(f.shipped_date,  f.required_date) as delay_days,
  CASE
    WHEN f.shipped_date IS NULL            THEN 'Not Shipped'
    WHEN f.shipped_date <= f.required_date THEN 'On Time'
    ELSE 'Late'
  END as delivery_status,

  -- Client
  dc.company_name  as customer_company,
  dc.contact_name  as customer_contact,
  dc.contact_title as customer_title,
  dc.address       as customer_address,
  dc.city          as customer_city,
  dc.region        as customer_region,
  dc.postal_code   as customer_postal_code,
  dc.country       as customer_country,
  dc.phone         as customer_phone,
  dc.fax           as customer_fax,

  -- Produit
  dp.product_name,
  dp.quantity_per_unit,
  dp.list_price        as product_list_price,
  dp.units_in_stock,
  dp.units_on_order,
  dp.reorder_level,
  dp.discontinued,
  dp.stock_status      as product_stock_status,
  dp.category_name,
  dp.category_description,

  -- Fournisseur
  ds.company_name  as supplier_company,
  ds.contact_name  as supplier_contact,
  ds.city          as supplier_city,
  ds.country       as supplier_country,
  ds.phone         as supplier_phone,

  -- Employé
  de.full_name     as employee_full_name,
  de.first_name    as employee_first_name,
  de.last_name     as employee_last_name,
  de.title         as employee_title,
  de.birth_date    as employee_birth_date,
  de.hire_date     as employee_hire_date,
  FLOOR(DATEDIFF(f.order_date, de.hire_date) / 365.25) as employee_tenure_years,
  de.city          as employee_city,
  de.country       as employee_country,
  de.reports_to    as employee_reports_to,

  -- Transporteur
  dsh.company_name as shipper_company,
  dsh.phone        as shipper_phone,

  -- Expédition
  dsi.ship_name,
  dsi.ship_address,
  dsi.ship_city,
  dsi.ship_region,
  dsi.ship_postal_code,
  dsi.ship_country,

  -- Métriques
  f.quantity_ordered,
  f.product_unit_price,
  f.discount_rate,
  f.freight_cost,
  f.gross_amount,
  f.discount_amount,
  f.net_amount,
  f.estimated_unit_cost,
  f.estimated_profit,
  f.profit_margin_pct,
  f.has_discount,
  CASE
    WHEN f.discount_rate = 0     THEN 'No Discount'
    WHEN f.discount_rate <= 0.05 THEN 'Small (<=5%)'
    WHEN f.discount_rate <= 0.15 THEN 'Medium (5-15%)'
    ELSE 'Large (>15%)'
  END as discount_bucket

FROM nessie.silver.fact_orders AT BRANCH main AS f

LEFT JOIN nessie.silver.dim_customer  AT BRANCH main AS dc  ON f.customer_key  = dc.customer_key
LEFT JOIN nessie.silver.dim_product   AT BRANCH main AS dp  ON f.product_key   = dp.product_key
LEFT JOIN nessie.silver.dim_employee  AT BRANCH main AS de  ON f.employee_key  = de.employee_key
LEFT JOIN nessie.silver.dim_supplier  AT BRANCH main AS ds  ON f.supplier_key  = ds.supplier_key
LEFT JOIN nessie.silver.dim_shipper   AT BRANCH main AS dsh ON f.shipper_key   = dsh.shipper_key
LEFT JOIN nessie.silver.dim_ship_info AT BRANCH main AS dsi ON f.shipinfo_key  = dsi.shipinfo_key
LEFT JOIN nessie.silver.dim_date      AT BRANCH main AS dd_order ON f.order_date_key = dd_order.date_key
