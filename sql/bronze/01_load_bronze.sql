-- ================================================================
-- Bronze Layer — Chargement des tables Iceberg depuis PostgreSQL
-- ================================================================
-- Prérequis :
--   1. Source "postgres_northwind" configurée dans Dremio
--      (PostgreSQL → host: postgres, port: 5432, db: northwind)
--   2. Source "nessie" configurée dans Dremio
--      (Nessie → endpoint: http://nessie:19120/api/v2,
--       AWS S3 endpoint: http://minio:9000,
--       bucket: dremio-lakehouse,
--       root path: /bronze)
-- ================================================================
-- Syntaxe Dremio/Nessie :
--   CREATE TABLE IF NOT EXISTS <source>.<namespace>.<table> AT BRANCH main
--   AS SELECT * FROM <source_postgres>.<schema>.<table>
--
--   • AT BRANCH main  : cible la branche principale du catalogue Nessie
--   • Pas de STORE AS ICEBERG : les tables d'une source Nessie sont
--     automatiquement au format Iceberg dans Dremio
-- ================================================================

-- Créer le namespace bronze dans Nessie (branche main)
CREATE FOLDER IF NOT EXISTS nessie.bronze AT BRANCH main;

-- ============================================================
-- 1. customers (93 lignes)
-- ============================================================
CREATE TABLE IF NOT EXISTS nessie.bronze.customers AT BRANCH main
AS SELECT * FROM postgres_northwind.public.customers;

-- ============================================================
-- 2. orders (830 lignes)
-- ============================================================
CREATE TABLE IF NOT EXISTS nessie.bronze.orders AT BRANCH main
AS SELECT * FROM postgres_northwind.public.orders;

-- ============================================================
-- 3. order_details (2155 lignes)
-- ============================================================
CREATE TABLE IF NOT EXISTS nessie.bronze.order_details AT BRANCH main
AS SELECT * FROM postgres_northwind.public.order_details;

-- ============================================================
-- 4. products (77 lignes)
-- ============================================================
CREATE TABLE IF NOT EXISTS nessie.bronze.products AT BRANCH main
AS SELECT * FROM postgres_northwind.public.products;

-- ============================================================
-- 5. categories (8 lignes)
-- ============================================================
CREATE TABLE IF NOT EXISTS nessie.bronze.categories AT BRANCH main
AS SELECT * FROM postgres_northwind.public.categories;

-- ============================================================
-- 6. suppliers (29 lignes)
-- ============================================================
CREATE TABLE IF NOT EXISTS nessie.bronze.suppliers AT BRANCH main
AS SELECT * FROM postgres_northwind.public.suppliers;

-- ============================================================
-- 7. employees (9 lignes)
-- ============================================================
CREATE TABLE IF NOT EXISTS nessie.bronze.employees AT BRANCH main
AS SELECT * FROM postgres_northwind.public.employees;

-- ============================================================
-- 8. shippers (3 lignes)
-- ============================================================
CREATE TABLE IF NOT EXISTS nessie.bronze.shippers AT BRANCH main
AS SELECT * FROM postgres_northwind.public.shippers;

-- ============================================================
-- 9. territories (53 lignes)
-- ============================================================
CREATE TABLE IF NOT EXISTS nessie.bronze.territories AT BRANCH main
AS SELECT * FROM postgres_northwind.public.territories;

-- ============================================================
-- 10. employee_territories (49 lignes)
-- ============================================================
CREATE TABLE IF NOT EXISTS nessie.bronze.employee_territories AT BRANCH main
AS SELECT * FROM postgres_northwind.public.employee_territories;

-- ============================================================
-- 11. region (4 lignes)
-- ============================================================
CREATE TABLE IF NOT EXISTS nessie.bronze.region AT BRANCH main
AS SELECT * FROM postgres_northwind.public.region;

-- ============================================================
-- 12. us_states (51 lignes)
-- ============================================================
CREATE TABLE IF NOT EXISTS nessie.bronze.us_states AT BRANCH main
AS SELECT * FROM postgres_northwind.public.us_states;

-- ============================================================
-- 13. customer_demographics
-- ============================================================
CREATE TABLE IF NOT EXISTS nessie.bronze.customer_demographics AT BRANCH main
AS SELECT * FROM postgres_northwind.public.customer_demographics;

-- ============================================================
-- 14. customer_customer_demo
-- ============================================================
CREATE TABLE IF NOT EXISTS nessie.bronze.customer_customer_demo AT BRANCH main
AS SELECT * FROM postgres_northwind.public.customer_customer_demo;

-- ============================================================
-- Vérification (décommenter et exécuter après le chargement)
-- ============================================================
-- SELECT 'customers'              AS table_name, COUNT(*) AS rows FROM nessie.bronze.customers AT BRANCH main
-- UNION ALL SELECT 'orders',              COUNT(*) FROM nessie.bronze.orders              AT BRANCH main
-- UNION ALL SELECT 'order_details',       COUNT(*) FROM nessie.bronze.order_details       AT BRANCH main
-- UNION ALL SELECT 'products',            COUNT(*) FROM nessie.bronze.products            AT BRANCH main
-- UNION ALL SELECT 'categories',          COUNT(*) FROM nessie.bronze.categories          AT BRANCH main
-- UNION ALL SELECT 'suppliers',           COUNT(*) FROM nessie.bronze.suppliers           AT BRANCH main
-- UNION ALL SELECT 'employees',           COUNT(*) FROM nessie.bronze.employees           AT BRANCH main
-- UNION ALL SELECT 'shippers',            COUNT(*) FROM nessie.bronze.shippers            AT BRANCH main
-- UNION ALL SELECT 'territories',         COUNT(*) FROM nessie.bronze.territories         AT BRANCH main
-- UNION ALL SELECT 'employee_territories',COUNT(*) FROM nessie.bronze.employee_territories AT BRANCH main
-- UNION ALL SELECT 'region',              COUNT(*) FROM nessie.bronze.region              AT BRANCH main
-- UNION ALL SELECT 'us_states',           COUNT(*) FROM nessie.bronze.us_states           AT BRANCH main
-- UNION ALL SELECT 'customer_demographics',COUNT(*) FROM nessie.bronze.customer_demographics AT BRANCH main
-- UNION ALL SELECT 'customer_customer_demo',COUNT(*) FROM nessie.bronze.customer_customer_demo AT BRANCH main
-- ORDER BY table_name;
