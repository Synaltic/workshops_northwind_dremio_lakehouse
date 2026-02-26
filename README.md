# Workshop : Architecture Lakehouse avec Dremio

**De PostgreSQL à l'Analytique avec la base Northwind**

---

> Ce workshop est proposé par **[Synaltic](https://www.synaltic.fr)**, cabinet spécialisé dans la conception et la mise en production d'architectures Data Lakehouse modernes.
> Vous construisez une plateforme de données et souhaitez être accompagnés ? **[Contactez-nous](https://www.synaltic.fr/contact).**

---

Ce workshop vous guide pas à pas dans la construction d'une architecture **Data Lakehouse 3 couches (Médaillon)** en utilisant :

- **PostgreSQL 15** — source opérationnelle (base Northwind)
- **Apache Iceberg** — format de table ouvert pour la couche physique
- **Project Nessie** — catalogue Iceberg (versioning Git-like)
- **MinIO** — stockage objet S3-compatible
- **Dremio OSS** — moteur de requête + couche sémantique virtuelle

---

## Les briques technologiques

> Si vous êtes déjà familier avec ces outils, passez directement à la section [Architecture cible](#architecture-cible).

### Dremio — le moteur de requête

**En une phrase :** Dremio interroge vos données là où elles se trouvent — sans les copier dans un entrepôt centralisé.

Dremio se connecte à des dizaines de sources (bases relationnelles, fichiers, APIs REST…) et expose une **interface SQL unifiée** depuis un simple navigateur. Les équipes analytiques posent leurs questions en SQL ; Dremio optimise, met en cache et renvoie les résultats.

Ce qu'on utilise dans ce workshop :
- **Virtual Datasets (VDS)** — des vues SQL nommées qui construisent les couches Silver et Gold sans dupliquer les données. Un VDS se comporte exactement comme une table pour l'utilisateur final.
- **Reflections** — des vues matérialisées gérées automatiquement. Dremio détecte quelles requêtes peuvent être servies depuis une Reflection et les redirige de façon transparente (accélération mesurée de 20–25× sur ce jeu de données).
- **Connecteurs intégrés** — PostgreSQL pour la source opérationnelle, Nessie/MinIO pour le stockage Iceberg.

### Apache Iceberg — le format de table ouvert

**En une phrase :** Iceberg donne aux fichiers Parquet les garanties d'une vraie base de données.

Un fichier Parquet brut ne sait pas ce qu'il contient ni ce qui a changé. Une table Iceberg ajoute une couche de métadonnées qui offre :

- **Transactions ACID** — aucune lecture partielle de données en cours d'écriture.
- **Time travel** — `SELECT … AT TIMESTAMP '2024-01-01'` interroge les données telles qu'elles étaient à cette date.
- **Évolution de schéma** — ajouter ou renommer une colonne sans réécrire les fichiers.
- **Partition pruning** — l'optimiseur ignore automatiquement les fichiers hors du filtre, sans que l'utilisateur ait à connaître le schéma de partitionnement.

Dans ce workshop, toutes les tables Bronze sont des tables Iceberg stockées dans MinIO.

### Project Nessie — le catalogue versionné

**En une phrase :** Nessie est au lac de données ce que Git est au code — il enregistre chaque modification et permet de travailler en isolation.

Nessie joue deux rôles :
1. **Annuaire** — il sait où se trouvent les fichiers de chaque table Iceberg dans MinIO (les métadonnées : liste des fichiers, schéma, snapshots).
2. **Versioning Git-like** — créations, mises à jour et suppressions sont associées à une branche (`main` dans ce workshop). On peut créer une branche expérimentale, y tester des transformations, puis merger ou abandonner sans impacter la production.

C'est Nessie qui permet d'écrire `AT BRANCH main` dans les requêtes SQL : on indique explicitement quelle "version" du catalogue on interroge.

### MinIO — le stockage objet

**En une phrase :** MinIO est un serveur de stockage compatible S3 qui tourne ici en local dans Docker.

MinIO stocke les fichiers physiques : données Parquet et métadonnées JSON des tables Iceberg. Son API est identique à Amazon S3 : les mêmes paramètres de connexion fonctionnent sans modification sur AWS S3, Azure Data Lake Storage ou Google Cloud Storage.

> En passant en production, seule la configuration de la source Nessie dans Dremio change (endpoint, credentials). Les scripts SQL de ce workshop restent identiques.

---

## Architecture cible

```
PostgreSQL (northwind)
    └──→ Dremio CTAS ──→ Bronze (tables Iceberg / Nessie / MinIO)
                                └──→ Silver VDS (dims + fact + OBT)
                                          └──→ Gold VDS (KPIs)
                                                    └──→ Reflections
```

```
┌──────────────────────────────────────────────────────────────────┐
│                        COUCHE GOLD                               │
│  sales_monthly_summary │ product_performance │ customer_analysis │
│  employee_metrics      │ inventory_status    │ shipping_analytics│
└────────────────────────────────┬─────────────────────────────────┘
                                 │ Agrégations SQL
┌────────────────────────────────▼─────────────────────────────────┐
│                       COUCHE SILVER                              │
│  obt_sales (OBT ★ + Reflections)                                │
│      └── fact_orders                                             │
│            ├── dim_customer   ├── dim_product   ├── dim_employee │
│            ├── dim_supplier   ├── dim_shipper   ├── dim_date     │
│            └── dim_ship_info                                     │
└────────────────────────────────┬─────────────────────────────────┘
                                 │ VDS Dremio (SQL virtuel)
┌────────────────────────────────▼─────────────────────────────────┐
│                       COUCHE BRONZE                              │
│  14 tables Iceberg physiques (Nessie / MinIO)                    │
│  customers │ orders │ order_details │ products │ categories       │
│  suppliers │ employees │ shippers │ territories │ region ...      │
└────────────────────────────────┬─────────────────────────────────┘
                                 │ CTAS depuis Dremio
┌────────────────────────────────▼─────────────────────────────────┐
│               PostgreSQL (source opérationnelle)                 │
│  northwind — 93 clients, 830 commandes, 2155 lignes de commande  │
└──────────────────────────────────────────────────────────────────┘
```

---

## Structure du projet

```
northwind_dremio_lakehouse/
├── docker-compose.yml              # 4 services : postgres, minio, nessie, dremio
├── .env.example                    # Variables d'environnement à copier en .env
├── README.md                       # Ce guide
├── init/
│   └── northwind.sql               # Script d'initialisation PostgreSQL
├── sql/
│   ├── bronze/
│   │   └── 01_load_bronze.sql      # CTAS PostgreSQL → Iceberg (14 tables)
│   ├── silver/
│   │   ├── 01_dim_customer.sql     # Dimension Client (SCD Type 2)
│   │   ├── 02_dim_product.sql      # Dimension Produit + catégorie
│   │   ├── 03_dim_employee.sql     # Dimension Employé (SCD Type 2)
│   │   ├── 04_dim_supplier.sql     # Dimension Fournisseur
│   │   ├── 05_dim_shipper.sql      # Dimension Transporteur
│   │   ├── 06_dim_date.sql         # Dimension Date (1996-2030)
│   │   ├── 07_dim_ship_info.sql    # Dimension Expédition
│   │   ├── 08_fact_orders.sql      # Table de faits (grain: ligne de commande)
│   │   └── 09_obt_sales.sql        # One Big Table (~80 colonnes) ★
│   ├── gold/
│   │   ├── 01_sales_monthly_summary.sql
│   │   ├── 02_product_performance.sql
│   │   ├── 03_customer_analysis.sql
│   │   ├── 04_employee_metrics.sql
│   │   ├── 05_inventory_status.sql
│   │   └── 06_shipping_analytics.sql
│   └── analytics/
│       └── sample_queries.sql      # 12 requêtes analytiques d'exemple
└── data_contracts/
    ├── bronze-northwind.yaml
    ├── silver-fact-orders.yaml
    ├── silver-obt-sales.yaml
    └── gold-sales-monthly.yaml
```

---

## Étape 0 — Prérequis

- **Docker Desktop** (ou Docker Engine + Compose) — version 24+
- **8 Go de RAM** disponibles pour les conteneurs
- Ports libres : `5432`, `9000`, `9001`, `9047`, `19120`, `31010`, `32010`
- Client SQL Dremio : navigateur web suffit (interface intégrée sur le port 9047)

---

## Étape 1 — Démarrage de l'infrastructure

> **Pourquoi cette étape ?** Le lakehouse repose sur 4 services interdépendants qui communiquent sur un réseau Docker interne. Aucune donnée ne peut être chargée, aucune vue créée, tant que ces services ne sont pas tous `healthy`. Cette étape pose la seule fondation sur laquelle tout le reste s'appuie.

```bash
# Cloner / télécharger ce projet
cd northwind_dremio_lakehouse

# Copier les variables d'environnement
cp .env.example .env

# Démarrer tous les services en arrière-plan
docker compose up -d

# Vérifier que les 4 services sont démarrés (status: healthy)
docker compose ps
```

Attendre ~60 secondes que tous les services soient prêts. Dremio est le plus long à démarrer.

**Vérification des services :**

| Service | URL | Identifiants |
|---------|-----|--------------|
| Dremio UI | http://localhost:9047 | À créer au premier démarrage |
| MinIO Console | http://localhost:9001 | minioadmin / minioadmin |
| Nessie API | http://localhost:19120/api/v2/config | — |
| PostgreSQL | localhost:5432 | northwind / northwind |

**Buckets MinIO créés automatiquement :**

| Bucket | Rôle |
|--------|------|
| `dremio-lakehouse` | Données Iceberg — tables Bronze (fichiers Parquet + métadonnées JSON) |
| `dremio-uploads` | Dist-path Dremio — stockage des Reflections et accélérations |

```bash
# Vérifier la santé des conteneurs
docker compose ps

# Vérifier les logs Dremio si nécessaire
docker compose logs dremio --tail=50
```

---

## Étape 2 — Premier accès Dremio

> **Pourquoi cette étape ?** Dremio n'a besoin d'aucun client installé — l'éditeur SQL, le catalogue de données, les profils d'exécution et la gestion des Reflections sont tous accessibles depuis le navigateur. C'est un avantage clé pour l'adoption en équipe : un analyste peut requêter le lakehouse sans configuration locale.

1. Ouvrir http://localhost:9047 dans un navigateur
2. **Créer un compte administrateur** (premier démarrage uniquement) :
   - Prénom / Nom : au choix
   - Email : admin@northwind.com
   - Mot de passe : Admin1234! (ou autre, mémoriser)
3. Valider — l'interface Dremio s'ouvre

---

## Étape 3 — Configuration source PostgreSQL

> **Pourquoi cette étape ?** Dremio fonctionne en **Data Virtualization** : les sources sont connectées, pas copiées. En déclarant PostgreSQL, on obtient un accès SQL direct aux données opérationnelles — sans ETL, sans pipeline, sans duplication. C'est la première démonstration de la philosophie Dremio : interroger les données là où elles vivent.

Dans Dremio, ajouter la source PostgreSQL :

**Navigation** : `Sources` (icône en bas à gauche) → `+ Add Source` → `PostgreSQL`

```
Nom de la source : postgres_northwind
Host             : postgres
Port             : 5432
Database Name    : northwind
Username         : northwind
Password         : northwind

Options avancées :
  - Record fetch size : 2000
  - SSL              : désactivé
```

Cliquer **Save** — Dremio détecte automatiquement les 13 tables Northwind dans `public`.

**Vérification :**
```sql
-- Dans l'éditeur SQL Dremio
SELECT COUNT(*) FROM postgres_northwind.public.customers;
-- → 93
SELECT COUNT(*) FROM postgres_northwind.public.orders;
-- → 830
```

---

## Étape 4 — Configuration source Nessie + MinIO

> **Pourquoi cette étape ?** Cette configuration est le cœur du lakehouse. Nessie devient le catalogue de référence (il sait où sont les données et gère leur historique), MinIO le stockage physique (il conserve les fichiers Parquet). Ensemble, ils forment le socle sur lequel Bronze, Silver et Gold vont s'appuyer. Sans cette source, Dremio ne peut ni écrire ni lire les tables Iceberg.

Ajouter la source Nessie (catalogue Iceberg) :

**Navigation** : `Sources` → `+ Add Source` → `Nessie`

```
Nom de la source    : nessie

General Settings :
  Endpoint URL      : http://nessie:19120/api/v2
  Authentication    : None
  Default Branch    : main                          ← obligatoire

Storage Settings :
  AWS Root Path     : dremio-lakehouse
  AWS Access Key    : minioadmin
  AWS Secret Key    : minioadmin

  Connection Properties (ajouter — 5 lignes obligatoires) :
    fs.s3a.endpoint                    = minio:9000
    fs.s3a.path.style.access           = true
    dremio.s3.compat                   = true
    fs.s3a.connection.ssl.enabled      = false
    fs.s3a.aws.credentials.provider    = org.apache.hadoop.fs.s3a.SimpleAWSCredentialsProvider
```

> **Pourquoi `Default Branch : main` est obligatoire ?**
> Sans ce champ, Dremio ne sait pas quelle branche Nessie parcourir
> quand on navigue dans la source. Il renvoie l'erreur
> `folder nessie.bronze at [/space/nessie/folder/bronze] not found`
> même si les tables existent bien dans la branche `main`.

> **Pourquoi `SimpleAWSCredentialsProvider` ?**
> Par défaut, Dremio tente de valider les credentials S3 via **AWS STS**.
> Avec MinIO, cet appel échoue avec `The security token included in the
> request is invalid`. Ce provider utilise directement la clé d'accès
> et le secret fournis ci-dessus, sans appel STS.

Cliquer **Save**.

**Vérification :**

Dans le panneau Sources (colonne gauche), `nessie` doit apparaître avec une icône verte.

En SQL, vérifier que la source répond (avant tout chargement Bronze, nessie est vide — c'est normal) :
```sql
-- Liste toutes les sources et espaces visibles par Dremio
SHOW SCHEMAS;
-- → nessie.main doit apparaître dans la liste
```

---

## Étape 5 — Couche Bronze — CTAS vers Iceberg

> **Pourquoi cette étape ?** La couche Bronze est une **copie fidèle et immuable** de la source opérationnelle. Son rôle est d'isoler les couches analytiques des aléas de PostgreSQL : coupures réseau, évolutions de schéma, charge sur la production. Une fois en Bronze, les données sont versionnées par Nessie (time travel possible), stockées en Parquet (compression, column pruning) et accessibles à tout outil compatible Iceberg sans toucher à la base source.

Exécuter le script `sql/bronze/01_load_bronze.sql` dans l'éditeur SQL Dremio.

Ce script copie les 14 tables PostgreSQL vers des **tables Iceberg physiques** dans Nessie/MinIO via des `CREATE OR REPLACE TABLE ... AS SELECT *`.

```sql
-- Coller le contenu de sql/bronze/01_load_bronze.sql dans l'éditeur Dremio
-- Exécuter table par table, ou tout d'un coup
```

**Vérification :**
```sql
SELECT 'customers'     AS table_name, COUNT(*) AS rows FROM nessie.bronze.customers
UNION ALL SELECT 'orders',            COUNT(*) FROM nessie.bronze.orders
UNION ALL SELECT 'order_details',     COUNT(*) FROM nessie.bronze.order_details
UNION ALL SELECT 'products',          COUNT(*) FROM nessie.bronze.products;
-- → 93 / 830 / 2155 / 77
```

Pour lister les tables disponibles dans le namespace bronze :
```sql
SHOW TABLES IN nessie.bronze;
```

**Rafraîchir les métadonnées pour voir les tables dans l'UI :**

Après le chargement, Dremio ne reflète pas immédiatement les nouvelles tables dans le panneau de navigation. Il faut forcer le rafraîchissement :

- **Via l'UI** : panneau Sources → clic sur `...` à droite de `nessie` → **Refresh Metadata**
- **Via SQL** (alternative) :
```sql
ALTER SOURCE nessie REFRESH STATUS;
```

Les tables `nessie.bronze.*` apparaissent alors dans le panneau de navigation sous la source `nessie → bronze`.

Les fichiers Parquet sont visibles dans MinIO : http://localhost:9001/browser/dremio-lakehouse

---

## Étape 6 — Couche Silver — Dimensions

> **Pourquoi cette étape ?** La couche Silver traduit des données brutes en un **modèle analytique cohérent**. Deux grandes écoles structurent ce champ depuis 30 ans :
>
> - **Bill Inmon** (*Building the Data Warehouse*, 1992) prône un entrepôt central normalisé (3NF), depuis lequel des data marts métier sont dérivés. Priorité à la cohérence globale et à l'absence de redondance.
> - **Ralph Kimball** (*The Data Warehouse Toolkit*, 1996) prône une **modélisation dimensionnelle** directement orientée vers les usages : des *tables de faits* (mesures) entourées de *tables de dimensions* (contexte), formant un schéma en étoile. Priorité à la performance et à l'intelligibilité pour les équipes analytiques.
>
> Ce workshop suit l'approche **Kimball** : les dimensions (`dim_customer`, `dim_product`…) portent le contexte descriptif ; la table de faits porte les métriques. Ce schéma en étoile est optimisé pour les agrégations analytiques et directement lisible par tout outil BI.

> **Syntaxe Dremio/Nessie — récapitulatif**
>
> | Objet | Syntaxe de création | Namespace | Clause branche |
> |-------|---------------------|-----------|----------------|
> | Table Iceberg (Bronze) | `CREATE TABLE IF NOT EXISTS … AT BRANCH main` | `nessie.bronze.*` | `AT BRANCH main` |
> | Vue Nessie (Silver/Gold) | `CREATE VIEW … AT BRANCH main` | `nessie.silver.*`, `nessie.gold.*` | `AT BRANCH main` |
> | VDS Dremio (Analytics) | `CREATE VDS` | `northwind.analytics.*` | — (espace Dremio) |
>
> Les requêtes sur les vues Nessie **doivent toujours** inclure `AT BRANCH main`.
> Les VDS Dremio (`northwind.analytics.*`) se référencent sans clause de branche.

Les vues Silver sont des **Nessie views** (`CREATE VIEW nessie.silver.* AT BRANCH main`), pas des espaces Dremio. Le namespace `nessie.silver` est créé automatiquement par la première instruction `CREATE FOLDER IF NOT EXISTS nessie.silver AT BRANCH main` dans le fichier 01.

**Ordre de création :** les dimensions 01→07 sont **indépendantes entre elles** (ordre libre), mais toutes doivent précéder `08_fact_orders.sql`, lui-même à créer avant `09_obt_sales.sql`.

Exécuter les fichiers dans l'éditeur SQL Dremio :

| Fichier | Vue créée | Lignes |
|---------|-----------|--------|
| `sql/silver/01_dim_customer.sql` | nessie.silver.dim_customer | 93 |
| `sql/silver/02_dim_product.sql` | nessie.silver.dim_product | 77 |
| `sql/silver/03_dim_employee.sql` | nessie.silver.dim_employee | 9 |
| `sql/silver/04_dim_supplier.sql` | nessie.silver.dim_supplier | 29 |
| `sql/silver/05_dim_shipper.sql` | nessie.silver.dim_shipper | 3 |
| `sql/silver/06_dim_date.sql` | nessie.silver.dim_date | 12 784 |
| `sql/silver/07_dim_ship_info.sql` | nessie.silver.dim_ship_info | ~100 |

> **Colonnes renommées dans `dim_date`** — Dremio interdit l'usage de mots réservés SQL comme noms de colonnes.
> Les colonnes suivantes ont été renommées en conséquence :
>
> | Nom original | Nom dans dim_date | Alias dans obt_sales |
> |--------------|-------------------|----------------------|
> | `year` | `year_num` | `order_year` |
> | `quarter` | `quarter_num` | `order_quarter` |
> | `month` | `month_num` | `order_month` |
> | `week` | `week_num` | `order_week` |
> | `day` | `day_of_month` | — |

```sql
SELECT COUNT(*) FROM nessie.silver.dim_customer AT BRANCH main;  -- → 93
SELECT * FROM nessie.silver.dim_date AT BRANCH main LIMIT 5;
```

---

## Étape 7 — Couche Silver — Table de faits

> **Pourquoi cette étape ?** La table de faits est le **centre du schéma en étoile**. Son concept clé est le **grain** : la plus petite unité de mesure représentée dans la table. Ici, le grain est la *ligne de commande* — un produit commandé dans une commande donnée. Chaque ligne porte les métriques (quantité, montant, remise) et des clés vers toutes les dimensions. Définir le grain avec précision est la décision architecturale la plus importante en modélisation Kimball : il détermine ce qu'on peut calculer et ce qu'on ne peut pas.

Exécuter `sql/silver/08_fact_orders.sql` dans Dremio.

La `fact_orders` joint les tables Bronze et résout les clés étrangères vers les dimensions.

```sql
SELECT COUNT(*) FROM nessie.silver.fact_orders AT BRANCH main;
-- → 2155 (identique à nessie.bronze.order_details)

SELECT COUNT(*) FROM nessie.silver.fact_orders AT BRANCH main WHERE customer_key = -1;
-- → 0
```

---

## Étape 8 — Couche Silver — One Big Table (OBT)

> **Pourquoi cette étape ?** La One Big Table est une alternative au schéma en étoile, particulièrement adaptée aux moteurs analytiques distribués comme Dremio, Spark ou BigQuery.
>
> Dans un schéma en étoile, chaque requête implique des jointures entre la table de faits et les dimensions. Ces jointures, réparties sur des nœuds distribués, engendrent du shuffle réseau coûteux. L'OBT élimine ces jointures en pré-dénormalisant toutes les informations dans une seule table.
>
> **Bénéfice dans une architecture distribuée :** les moteurs comme Dremio exploitent deux optimisations Iceberg directement sur l'OBT :
> - **Column pruning** — seules les colonnes demandées par la requête sont lues depuis les fichiers Parquet. Sur ~80 colonnes, une agrégation sur 4 colonnes ne lit que 5 % des données physiques.
> - **Partition pruning** — l'OBT est partitionné par `order_year`. Une requête filtrée sur 1997 ignore les fichiers des autres années sans les ouvrir.
>
> **Contrepartie :** la redondance des données (les attributs client sont répétés pour chaque ligne de commande du même client). Sur Northwind (2 155 lignes), l'impact est négligeable. Sur des milliards de lignes, ce choix se pèse en fonction du volume et de la fréquence des mises à jour.

Exécuter `sql/silver/09_obt_sales.sql` dans Dremio.

L'OBT dénormalise fact_orders + toutes les dimensions en ~80 colonnes.

```sql
SELECT COUNT(*) FROM nessie.silver.obt_sales AT BRANCH main;
-- → 2155

SELECT * FROM nessie.silver.obt_sales AT BRANCH main LIMIT 3;

SELECT ABS(
  (SELECT COUNT(*) FROM nessie.silver.obt_sales    AT BRANCH main) -
  (SELECT COUNT(*) FROM nessie.silver.fact_orders  AT BRANCH main)
) AS diff;
-- → 0
```

---

## Étape 9 — Dremio Reflections (accélération)

> **Pourquoi cette étape ?** Les Reflections sont le mécanisme d'accélération central de Dremio. Ce sont des vues matérialisées **gérées de façon autonome** : Dremio décide automatiquement quelle Reflection utiliser pour répondre à une requête, sans que l'utilisateur ait à modifier ses requêtes ni à connaître leur existence.
>
> Deux types complémentaires :
> - **Raw Reflection** — matérialise les données telles quelles, avec tri et partitionnement optimisés. Idéale pour les requêtes de consultation détaillée et les exports.
> - **Aggregation Reflection** — pré-agrège les données sur des dimensions et mesures définies. Une requête `GROUP BY order_year` sera servie depuis cette Reflection en millisecondes au lieu de scanner l'OBT complet.
>
> Dremio invalide et replanifie automatiquement les Reflections quand les données sources changent.
>
> Pour approfondir : **[Dremio University](https://university.dremio.com)** propose des modules gratuits sur les Reflections, le query planning et l'optimisation des performances en production.

Les Reflections sont les **vues matérialisées** de Dremio. Elles accélèrent les requêtes 20-25x.

**Activer les Reflections sur `nessie.silver.obt_sales` :**

1. Dans Dremio, naviguer vers `nessie` → `silver` → `obt_sales`
2. Cliquer sur `Reflections` (onglet en haut)
3. Activer **Raw Reflection** :
   - Name : `obt_sales_raw_reflection`
   - Display Fields : order_key, order_id, order_date, customer_company, customer_country, product_name, category_name, employee_full_name, quantity_ordered, net_amount, delivery_status, profit_margin_pct
   - Sort : order_date DESC
   - Partition : order_year
4. Activer **Aggregation Reflection** :
   - Name : `obt_sales_agg_reflection`
   - Dimensions : order_date, order_year, order_quarter, order_month, customer_country, customer_company, category_name, product_name, employee_full_name, delivery_status, discount_bucket
   - Measures : SUM(net_amount), SUM(quantity_ordered), SUM(estimated_profit), COUNT(*), COUNT(DISTINCT order_id)
   - Partition : order_year, order_quarter
5. Cliquer **Save**

**Vérifier l'utilisation des Reflections :**
```sql
-- Activer le profil d'exécution
SELECT order_year, SUM(net_amount) as revenue
FROM nessie.silver.obt_sales AT BRANCH main
GROUP BY order_year;
-- → Dans le profil, "Reflection Used" doit apparaître en vert
```

---

## Étape 10 — Couche Gold — Vues KPI

> **Pourquoi cette étape ?** La couche Gold matérialise les **KPIs métier prêts à consommer**. Contrairement à Silver (modèle logique pour les data engineers) et Bronze (réplique technique), Gold parle le langage des utilisateurs : "ventes du mois", "taux de livraison à temps", "segmentation clients". Ces vues deviennent les points d'entrée officiels pour les outils BI, les dashboards et les rapports — stables, documentés, et indépendants des détails d'implémentation des couches inférieures.

Exécuter les 6 vues Gold dans l'éditeur SQL Dremio. Le namespace `nessie.gold` est créé par le fichier 01 (`CREATE FOLDER IF NOT EXISTS nessie.gold AT BRANCH main`).

| Fichier | Vue créée | Description |
|---------|-----------|-------------|
| `sql/gold/01_sales_monthly_summary.sql` | nessie.gold.sales_monthly_summary | Ventes par mois |
| `sql/gold/02_product_performance.sql` | nessie.gold.product_performance | Performance produits |
| `sql/gold/03_customer_analysis.sql` | nessie.gold.customer_analysis | Segmentation clients |
| `sql/gold/04_employee_metrics.sql` | nessie.gold.employee_metrics | KPIs commerciaux |
| `sql/gold/05_inventory_status.sql` | nessie.gold.inventory_status | Alertes stock |
| `sql/gold/06_shipping_analytics.sql` | nessie.gold.shipping_analytics | Performance logistique |

```sql
SELECT * FROM nessie.gold.sales_monthly_summary AT BRANCH main ORDER BY order_year DESC, order_month DESC LIMIT 12;
SELECT * FROM nessie.gold.product_performance   AT BRANCH main WHERE rank_overall <= 10;
SELECT * FROM nessie.gold.customer_analysis     AT BRANCH main WHERE customer_segment = 'VIP (10+ orders)';
```

---

## Étape 11 — Data Contracts — Gouvernance

> **Pourquoi cette étape ?** Un **data contract** est un accord formel entre le producteur d'un jeu de données et ses consommateurs. Il documente le schéma attendu, les règles de qualité (unicité, complétude, plages de valeurs acceptables), les propriétaires et les SLAs. Sans contrat, une colonne renommée ou une table vide peut casser silencieusement des dizaines de dashboards en production sans que personne ne soit alerté. Les fichiers YAML ici suivent la spécification **dataContractSpecification 1.1.0**, un standard émergent du marché de la data governance.

Les data contracts définissent les contrats de qualité pour chaque couche.

**Fichiers disponibles :**
- `data_contracts/bronze-northwind.yaml` — Bronze layer (14 tables Iceberg)
- `data_contracts/silver-fact-orders.yaml` — Silver fact table
- `data_contracts/silver-obt-sales.yaml` — Silver OBT (vue ancre)
- `data_contracts/gold-sales-monthly.yaml` — Gold monthly KPIs

**Exécuter les quality checks SQL définis dans les contrats :**

```sql
-- Check 1 : Bronze row counts
SELECT COUNT(*) FROM nessie.bronze.customers;    -- mustBe: 93
SELECT COUNT(*) FROM nessie.bronze.orders;        -- mustBe: 830
SELECT COUNT(*) FROM nessie.bronze.order_details; -- mustBe: 2155

-- Check 2 : Intégrité référentielle Silver
SELECT COUNT(*)
FROM nessie.silver.fact_orders AT BRANCH main AS f
LEFT JOIN nessie.silver.dim_customer AT BRANCH main AS d ON f.customer_key = d.customer_key
WHERE f.customer_key != -1 AND d.customer_key IS NULL;
-- → 0

-- Check 3 : Cohérence OBT vs fact
SELECT ABS(
  (SELECT COUNT(*) FROM nessie.silver.obt_sales   AT BRANCH main) -
  (SELECT COUNT(*) FROM nessie.silver.fact_orders AT BRANCH main)
);
-- → 0

-- Check 4 : Somme Gold = somme Silver
SELECT ABS(
  (SELECT SUM(net_revenue) FROM nessie.gold.sales_monthly_summary AT BRANCH main) -
  (SELECT SUM(net_amount)  FROM nessie.silver.obt_sales           AT BRANCH main)
) < 0.01;
-- → 1 (true)
```

---

## Étape 12 — Cas d'usage analytiques

> **Pourquoi cette étape ? — Les Espaces Dremio comme couche de gouvernance**
>
> Les **Espaces** (`Spaces`) Dremio sont bien plus que des dossiers. Ils constituent la couche d'**exposition et de gouvernance** du lakehouse :
>
> - **Catalogue découvrable** — un espace regroupe des VDS thématiques (par domaine métier, par équipe, par projet) et les rend visibles et navigables depuis l'interface. Un analyste trouve `northwind.analytics.customer_rfm` sans connaître les tables Bronze.
> - **Data Products** — chaque VDS est un produit de données : nommé, documenté, stable. L'utilisateur métier consomme une vue sémantique ; les détails d'implémentation (7 tables Bronze, 3 jointures) sont invisibles pour lui.
> - **Contrôle d'accès granulaire** — les permissions Dremio s'appliquent à l'espace et se propagent aux VDS qu'il contient. L'équipe Data Engineering crée les VDS ; les équipes BI y accèdent en lecture seule, sans jamais toucher aux couches Bronze ou Silver.
> - **Séparation des couches** — Nessie gère le stockage et la logique (`nessie.*`) ; les Espaces Dremio gèrent la couche sémantique exposée aux consommateurs (`northwind.*`). Cette séparation permet de faire évoluer l'implémentation sans impacter les utilisateurs finaux.

Le fichier `sql/analytics/sample_queries.sql` crée 10 VDS dans l'espace Dremio `northwind/analytics`.

**Prérequis — créer l'espace et le dossier dans l'interface Dremio :**

1. Dans la barre de navigation gauche, cliquer sur **Spaces**
2. Cliquer sur **+ Add Space**
3. Nommer l'espace `northwind` → **Save**
4. Ouvrir l'espace `northwind` (clic sur son nom)
5. Cliquer sur **+ New Folder**
6. Nommer le dossier `analytics` → **Save**

L'espace `northwind` et le dossier `analytics` sont maintenant visibles dans le panneau gauche. La ligne `CREATE FOLDER IF NOT EXISTS northwind.analytics` du script est alors facultative mais inoffensive.

Exécuter ensuite `sql/analytics/sample_queries.sql` dans l'éditeur SQL.

| VDS créé | Description |
|----------|-------------|
| `northwind.analytics.top_products` | Top produits par revenu |
| `northwind.analytics.discounts_by_category` | Analyse des remises |
| `northwind.analytics.quarterly_performance_by_country` | Performance trimestrielle |
| `northwind.analytics.customer_rfm` | Segmentation RFM |
| `northwind.analytics.on_time_delivery_by_shipper` | Taux de livraison |
| `northwind.analytics.monthly_revenue_trend` | Tendance mensuelle |
| `northwind.analytics.reorder_alerts` | Alertes stock |
| `northwind.analytics.employee_ranking` | Classement commerciaux |
| `northwind.analytics.revenue_heatmap` | Heatmap pays × catégorie |
| `northwind.analytics.quality_checks` | Cohérence Bronze → Silver → OBT |

---

## Étape 13 — Prochaines étapes

### CDC — Change Data Capture
- Intégrer **Debezium** pour capturer les changements PostgreSQL en temps réel
- Écrire les deltas directement dans les tables Iceberg Bronze (MERGE INTO)

### SCD Type 2 — Historisation des dimensions
Implémenter un vrai Type 2 avec Dremio + Iceberg :
```sql
-- Expire l'ancienne version
UPDATE nessie.bronze.customers
SET valid_to = CURRENT_TIMESTAMP, is_current = FALSE
WHERE customer_id = 'ALFKI' AND is_current = TRUE;

-- Insère la nouvelle version
INSERT INTO nessie.bronze.customers VALUES ('ALFKI', 'New Name', ..., CURRENT_TIMESTAMP, NULL, TRUE);
```

### Time Travel Nessie
```sql
-- Interroger les données à une date passée
SELECT * FROM nessie.bronze.customers AT TIMESTAMP '2024-01-15 10:00:00';

-- Créer une branche pour tester sans impacter la production
-- Via l'API Nessie : POST /api/v2/trees/branch
```

### Connexion outils BI
- **Tableau** : Sources → Dremio → JDBC (port 31010)
- **Power BI** : Get Data → Arrow Flight (port 32010)
- **Apache Superset** : SQLAlchemy URI `dremio+flight://admin:password@localhost:32010/?UseEncryption=false`

### ML avec DuckDB / Python
```python
import duckdb
conn = duckdb.connect()
conn.execute("INSTALL httpfs; LOAD httpfs;")
df = conn.execute("""
    SELECT * FROM read_parquet('s3://dremio-lakehouse/bronze/customers/**/*.parquet',
                               endpoint_override='localhost:9000',
                               use_ssl=false,
                               key_id='minioadmin',
                               secret='minioadmin')
""").df()
```

---

## Référence rapide

### Commandes Docker utiles

```bash
# Arrêter les services
docker compose down

# Arrêter et supprimer les volumes (repart de zéro)
docker compose down -v

# Voir les logs en temps réel
docker compose logs -f dremio

# Redémarrer un service
docker compose restart nessie
```

### Récapitulatif des objets créés

| Couche | Type | Objets | Lignes |
|--------|------|--------|--------|
| Bronze | Tables Iceberg (Nessie/MinIO) | 14 tables | ~1 000 |
| Silver | Vues Nessie (`AT BRANCH main`) | 7 dims + 1 fact + 1 OBT | 2 155 (fact) |
| Gold | Vues Nessie (`AT BRANCH main`) | 6 vues KPI | — |
| Analytics | VDS Dremio (Spaces) | 10 vues analytiques | — |

### Checklist rapide

**Bronze** ✓
- [ ] Source `postgres_northwind` configurée dans Dremio
- [ ] Source `nessie` configurée dans Dremio
- [ ] 14 tables Iceberg créées via `01_load_bronze.sql`

**Silver** ✓
- [ ] Espace `Silver` créé dans Dremio
- [ ] 7 dimensions créées (01→07)
- [ ] `fact_orders` créée (08)
- [ ] `obt_sales` créée (09)
- [ ] Reflections activées sur `obt_sales` (Raw + Aggregation)

**Gold** ✓
- [ ] Espace `Gold` créé dans Dremio
- [ ] 6 vues KPI créées (01→06)

**Gouvernance** ✓
- [ ] Quality checks SQL validés
- [ ] Data contracts documentés

---

## Bilan — Ce que Dremio apporte à ce projet

### Rapidité de mise en œuvre

En moins d'une heure, sans pipeline ETL, sans orchestrateur, sans code applicatif : 14 tables chargées en Bronze, un schéma en étoile complet en Silver, une OBT, 6 vues Gold agrégées et 10 VDS analytiques — le tout opérationnel depuis un seul `docker compose up`. Un projet équivalent avec une stack traditionnelle (Spark + Hive Metastore + Airflow + dbt) demanderait plusieurs jours de configuration rien que pour l'infrastructure.

### Performance sans infrastructure dédiée

Les Reflections transforment Dremio en moteur d'accélération automatique. Un dashboard qui scannerait 2 155 lignes en SQL brut interroge désormais une Aggregation Reflection pré-calculée — transparence totale pour l'utilisateur. En production sur des milliards de lignes, ce mécanisme élimine le besoin de couches de cache ad hoc (Redis, cubes OLAP, Druid) : Dremio gère, invalide et replanifie les matérialisations lui-même.

### Facilité d'appropriation

L'éditeur SQL intégré, les profils d'exécution visuels, la navigation dans les sources et le catalogue de Reflections sont accessibles à tout analyste maîtrisant SQL — sans connaître Iceberg, Nessie ou Parquet. La séparation des rôles est naturelle : l'équipe Data Engineering configure les sources et les Spaces ; les équipes analytiques consomment les VDS sans friction.

### Écosystème ouvert, pas de vendor lock-in

Toutes les couches (Bronze Iceberg, Silver/Gold Nessie views) sont lisibles par n'importe quel outil compatible Apache Iceberg : Spark, Trino, DuckDB, PyIceberg, Apache Flink… Dremio n'est pas une boîte noire propriétaire — c'est le moteur de requête d'un écosystème open source. Si demain Dremio est remplacé, les données restent dans MinIO au format Iceberg, accessibles sans migration.

| Dimension | Avec Dremio + Iceberg + Nessie | Stack traditionnel |
|-----------|--------------------------------|--------------------|
| Mise en œuvre | < 1 heure (Docker) | Plusieurs jours |
| Couche sémantique | VDS SQL natif | dbt + catalogue séparé |
| Accélération | Reflections automatiques | Cache manuel (Redis, OLAP) |
| Versioning données | Nessie natif | Hive Metastore limité |
| Client utilisateur | Navigateur web | Driver JDBC + outil BI |
| Portabilité | Format Iceberg ouvert | Souvent propriétaire |

---

## Dépannage

### Dremio ne démarre pas
```bash
docker compose logs dremio | grep ERROR
# Si mémoire insuffisante, augmenter DREMIO_MEMORY_MB dans .env
```

### Nessie démarre mais perd les données au redémarrage

Vérifier que le service Nessie utilise bien JDBC (pas IN_MEMORY) :
```bash
docker compose logs nessie | grep "store.type"
# Doit afficher : nessie.version.store.type=JDBC
```
Si IN_MEMORY apparaît, vérifier que le service `postgres` est `healthy` avant que Nessie démarre.

### Erreur "folder nessie.bronze not found" — tables invisibles dans l'UI

Deux causes possibles, à vérifier dans l'ordre :

**1. Default Branch non renseigné dans la config source**
Éditer la source `nessie` (Sources → clic sur `nessie` → Edit) et vérifier que le champ **Default Branch** est bien `main`. Sans ce champ, Dremio ne sait pas quelle branche parcourir.

**2. Cache de métadonnées périmé**
Même avec le bon Default Branch, les tables créées par CTAS ne sont pas visibles immédiatement. Forcer le rafraîchissement :
- UI : `...` à droite de la source `nessie` → **Refresh Metadata**
- SQL : `ALTER SOURCE nessie REFRESH STATUS;`

### Erreur "Credential Verification failed / security token invalid" sur la source Nessie

Dremio tente d'appeler AWS STS pour valider les credentials MinIO — cela échoue toujours car MinIO n'est pas AWS.

**Vérifier que la propriété suivante est bien présente dans les Connection Properties :**
```
fs.s3a.aws.credentials.provider = org.apache.hadoop.fs.s3a.SimpleAWSCredentialsProvider
```
Sans elle, Dremio ignore les clés fournies et tente une authentification STS qui renvoie HTTP 403.

### Nessie inaccessible depuis Dremio
```bash
# Vérifier que Nessie répond
curl http://localhost:19120/api/v2/config
# Vérifier la résolution DNS interne
docker compose exec dremio curl http://nessie:19120/api/v2/config
```

### MinIO bucket manquant
```bash
# Recréer le bucket manuellement
docker compose run --rm minio-init
```

### CTAS Bronze échoue
- Vérifier que la source `postgres_northwind` est bien connectée (icône verte dans Dremio)
- Vérifier que la source `nessie` est bien connectée avec les bonnes propriétés S3
- Exécuter les CTAS table par table pour identifier l'erreur

### VDS Silver échoue
- S'assurer que le Bronze est chargé (toutes les tables `nessie.bronze.*` existent)
- Créer les 7 dimensions 01→07 (ordre libre entre elles) avant fact_orders
- Créer fact_orders (08) avant obt_sales (09)

---

## Vous avez un projet de Data Lakehouse ? Parlons-en.

Ce workshop est une réalisation de **[Synaltic](https://www.synaltic.fr)**, cabinet spécialisé dans la construction d'architectures data modernes sur des technologies open source.

Nous menons des projets de bout en bout :

- **Architecture & conception** — choix technologiques, modélisation Bronze / Silver / Gold, gouvernance
- **Mise en production** — déploiement cloud ou on-premise, performance, sécurité, pipelines de données
- **Formation & transfert de compétences** — Dremio, Apache Iceberg, Nessie, Spark, dbt, et l'écosystème lakehouse au sens large
- **Accompagnement des équipes** — de l'évaluation technologique jusqu'à l'autonomie des équipes data

Que vous en soyez à l'évaluation de la stack, à la construction de votre première couche Bronze, ou à l'industrialisation d'un lakehouse existant — nous pouvons vous aider à avancer plus vite.

**[→ Contactez Synaltic](https://www.synaltic.fr/contact)**

| Canal | |
|-------|-|
| Site web | [synaltic.fr](https://www.synaltic.fr) |
| Email | [contact@synaltic.fr](mailto:contact@synaltic.fr) |
| LinkedIn | [linkedin.com/company/synaltic](https://www.linkedin.com/company/synaltic-data/) |
