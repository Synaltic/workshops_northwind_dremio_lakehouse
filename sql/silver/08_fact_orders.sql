-- ================================================================
-- Silver — fact_orders
-- Table de faits des commandes
-- Grain : Ligne de commande (order_detail) — 2 155 lignes
-- ================================================================

CREATE VIEW nessie.silver.fact_orders AT BRANCH main AS
SELECT
  -- Clé de substitution
  ROW_NUMBER() OVER (ORDER BY od.order_id, od.product_id) as order_key,

  -- Identifiant opérationnel
  od.order_id,

  -- Clés étrangères vers les dimensions
  COALESCE(dc.customer_key,  -1) as customer_key,
  COALESCE(dp.product_key,   -1) as product_key,
  COALESCE(de.employee_key,  -1) as employee_key,
  COALESCE(ds.supplier_key,  -1) as supplier_key,
  COALESCE(dsh.shipper_key,  -1) as shipper_key,
  COALESCE(dsi.shipinfo_key, -1) as shipinfo_key,

  -- Clés temporelles (format YYYYMMDD)
  COALESCE(CAST(TO_CHAR(o.order_date,    'YYYYMMDD') AS INTEGER), -1) as order_date_key,
  COALESCE(CAST(TO_CHAR(o.required_date, 'YYYYMMDD') AS INTEGER), -1) as required_date_key,
  COALESCE(CAST(TO_CHAR(o.shipped_date,  'YYYYMMDD') AS INTEGER), -1) as shipped_date_key,

  -- Métriques
  od.quantity                                             as quantity_ordered,
  od.unit_price                                          as product_unit_price,
  od.discount                                            as discount_rate,
  o.freight                                              as freight_cost,
  od.unit_price * od.quantity                            as gross_amount,
  od.unit_price * od.quantity * od.discount              as discount_amount,
  od.unit_price * od.quantity * (1 - od.discount)        as net_amount,
  od.unit_price * 0.60                                   as estimated_unit_cost,
  (od.unit_price * od.quantity * (1 - od.discount))
    - (od.unit_price * 0.60 * od.quantity)               as estimated_profit,
  CASE
    WHEN od.unit_price * od.quantity * (1 - od.discount) > 0
    THEN ((od.unit_price * od.quantity * (1 - od.discount))
          - (od.unit_price * 0.60 * od.quantity))
         / (od.unit_price * od.quantity * (1 - od.discount)) * 100
    ELSE 0
  END                                                    as profit_margin_pct,
  CASE WHEN od.discount > 0 THEN 1 ELSE 0 END            as has_discount,

  -- Dates brutes
  o.order_date,
  o.required_date,
  o.shipped_date

FROM nessie.bronze.order_details AT BRANCH main AS od

INNER JOIN nessie.bronze.orders AT BRANCH main AS o
  ON od.order_id = o.order_id

LEFT JOIN nessie.silver.dim_customer AT BRANCH main AS dc
  ON o.customer_id = dc.customer_id
  AND dc.is_current = TRUE

LEFT JOIN nessie.silver.dim_product AT BRANCH main AS dp
  ON od.product_id = dp.product_id
  AND dp.is_current = TRUE

LEFT JOIN nessie.silver.dim_employee AT BRANCH main AS de
  ON o.employee_id = de.employee_id
  AND de.is_current = TRUE

LEFT JOIN nessie.silver.dim_supplier AT BRANCH main AS ds
  ON dp.supplier_id = ds.supplier_id

LEFT JOIN nessie.silver.dim_shipper AT BRANCH main AS dsh
  ON o.ship_via = dsh.shipper_id

LEFT JOIN nessie.silver.dim_ship_info AT BRANCH main AS dsi
  ON COALESCE(o.ship_name,    'Unknown') = dsi.ship_name
  AND COALESCE(o.ship_address, 'Unknown') = dsi.ship_address
  AND COALESCE(o.ship_city,    'Unknown') = dsi.ship_city
