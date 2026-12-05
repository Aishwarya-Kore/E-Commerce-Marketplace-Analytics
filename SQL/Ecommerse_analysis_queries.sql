/* =====================================================================
   OLIST E-COMMERCE ANALYTICS - FULL CORRECTED SCRIPT (PostgreSQL)

   HOW TO RUN
   - Sections 1, 2, 4, 5, 6, 7: run in pgAdmin / DBeaver / psql.
   - Section 3 (\copy) works ONLY in psql. Easiest: save this file and run
        psql -U postgres -d your_db -f olist_ecommerce_full_corrected.sql
     (change the file paths in Section 3 first).

   WHAT WAS FIXED vs YOUR ORIGINAL
   1. Added the missing customers \copy and fixed load ORDER (FK safety).
   2. bi_fact_sales no longer joins the raw payments table (that caused
      row fan-out and overstated revenue). It uses bi_payments_order.
   3. Order-level values (payment_value, payment_installments) are shown
      only on the first item row of each order, so SUM/AVERAGE in DAX
      do not double count. Column names are unchanged so Power BI keeps working.
   4. Review tie-break added to bi_fact_review_latest (deterministic).
   5. Review score moved into bi_fact_order (one row per order).
   6. New stage columns: seller_processing_days, carrier_transit_days,
      days_vs_estimate (for warehouse-vs-courier style analysis).
   7. Removed redundant indexes (primary keys already index those columns).
   ===================================================================== */


/* =====================================================================
   1. TABLES
   ===================================================================== */

DROP TABLE IF EXISTS olist_order_reviews_dataset      CASCADE;
DROP TABLE IF EXISTS olist_order_payments_dataset     CASCADE;
DROP TABLE IF EXISTS olist_order_items_dataset        CASCADE;
DROP TABLE IF EXISTS olist_orders_dataset             CASCADE;
DROP TABLE IF EXISTS olist_customers_dataset          CASCADE;
DROP TABLE IF EXISTS olist_sellers_dataset            CASCADE;
DROP TABLE IF EXISTS olist_products_dataset           CASCADE;
DROP TABLE IF EXISTS olist_geolocation_dataset        CASCADE;
DROP TABLE IF EXISTS product_category_name_translation CASCADE;

CREATE TABLE olist_customers_dataset (
    customer_id              TEXT PRIMARY KEY,   -- one per ORDER
    customer_unique_id       TEXT,               -- the real person
    customer_zip_code_prefix TEXT,
    customer_city            TEXT,
    customer_state           TEXT
);

CREATE TABLE olist_geolocation_dataset (
    geolocation_zip_code_prefix TEXT,
    geolocation_lat             NUMERIC,
    geolocation_lng             NUMERIC,
    geolocation_city            TEXT,
    geolocation_state           TEXT
);

CREATE TABLE olist_products_dataset (
    product_id                 TEXT PRIMARY KEY,
    product_category_name      TEXT,
    product_name_lenght        INTEGER,
    product_description_lenght INTEGER,
    product_photos_qty         INTEGER,
    product_weight_g           INTEGER,
    product_length_cm          INTEGER,
    product_height_cm          INTEGER,
    product_width_cm           INTEGER
);

CREATE TABLE olist_sellers_dataset (
    seller_id              TEXT PRIMARY KEY,
    seller_zip_code_prefix TEXT,
    seller_city            TEXT,
    seller_state           TEXT
);

CREATE TABLE olist_orders_dataset (
    order_id                      TEXT PRIMARY KEY,
    customer_id                   TEXT,
    order_status                  TEXT,
    order_purchase_timestamp      TIMESTAMP,
    order_approved_at             TIMESTAMP,
    order_delivered_carrier_date  TIMESTAMP,
    order_delivered_customer_date TIMESTAMP,
    order_estimated_delivery_date TIMESTAMP
);

CREATE TABLE olist_order_items_dataset (
    order_id            TEXT,
    order_item_id       INTEGER,
    product_id          TEXT,
    seller_id           TEXT,
    shipping_limit_date TIMESTAMP,
    price               NUMERIC,
    freight_value       NUMERIC,
    PRIMARY KEY (order_id, order_item_id)        -- natural key
);

CREATE TABLE olist_order_payments_dataset (
    order_id             TEXT,
    payment_sequential   INTEGER,
    payment_type         TEXT,
    payment_installments INTEGER,
    payment_value        NUMERIC
);

CREATE TABLE olist_order_reviews_dataset (
    review_id               TEXT,                -- NOT unique in raw data
    order_id                TEXT,
    review_score            INTEGER,
    review_comment_title    TEXT,
    review_comment_message  TEXT,
    review_creation_date    TIMESTAMP,
    review_answer_timestamp TIMESTAMP
);

CREATE TABLE product_category_name_translation (
    product_category_name         TEXT PRIMARY KEY,
    product_category_name_english TEXT
);


/* =====================================================================
   2. FOREIGN KEYS
   ===================================================================== */

ALTER TABLE olist_orders_dataset
  ADD CONSTRAINT fk_orders_customers
  FOREIGN KEY (customer_id) REFERENCES olist_customers_dataset(customer_id);

ALTER TABLE olist_order_items_dataset
  ADD CONSTRAINT fk_items_orders   FOREIGN KEY (order_id)   REFERENCES olist_orders_dataset(order_id),
  ADD CONSTRAINT fk_items_products FOREIGN KEY (product_id) REFERENCES olist_products_dataset(product_id),
  ADD CONSTRAINT fk_items_sellers  FOREIGN KEY (seller_id)  REFERENCES olist_sellers_dataset(seller_id);

ALTER TABLE olist_order_payments_dataset
  ADD CONSTRAINT fk_payments_orders
  FOREIGN KEY (order_id) REFERENCES olist_orders_dataset(order_id);

ALTER TABLE olist_order_reviews_dataset
  ADD CONSTRAINT fk_reviews_orders
  FOREIGN KEY (order_id) REFERENCES olist_orders_dataset(order_id);


/* =====================================================================
   3. LOAD DATA (psql only) - parents first, children after
      Change the folder path to where your CSV files are.
   ===================================================================== */

\copy olist_customers_dataset          FROM 'C:/Users/91955/Downloads/archive/olist_customers_dataset.csv'          DELIMITER ',' CSV HEADER;
\copy olist_products_dataset           FROM 'C:/Users/91955/Downloads/archive/olist_products_dataset.csv'           DELIMITER ',' CSV HEADER;
\copy olist_sellers_dataset            FROM 'C:/Users/91955/Downloads/archive/olist_sellers_dataset.csv'            DELIMITER ',' CSV HEADER;
\copy product_category_name_translation FROM 'C:/Users/91955/Downloads/archive/product_category_name_translation.csv' DELIMITER ',' CSV HEADER;
\copy olist_geolocation_dataset        FROM 'C:/Users/91955/Downloads/archive/olist_geolocation_dataset.csv'        DELIMITER ',' CSV HEADER;
\copy olist_orders_dataset             FROM 'C:/Users/91955/Downloads/archive/olist_orders_dataset.csv'             DELIMITER ',' CSV HEADER;
\copy olist_order_items_dataset        FROM 'C:/Users/91955/Downloads/archive/olist_order_items_dataset.csv'        DELIMITER ',' CSV HEADER;
\copy olist_order_payments_dataset     FROM 'C:/Users/91955/Downloads/archive/olist_order_payments_dataset.csv'     DELIMITER ',' CSV HEADER;
\copy olist_order_reviews_dataset      FROM 'C:/Users/91955/Downloads/archive/olist_order_reviews_dataset.csv'      DELIMITER ',' CSV HEADER;


/* =====================================================================
   4. INDEXES (primary keys already index order_id / customer_id etc.)
   ===================================================================== */

CREATE INDEX IF NOT EXISTS ix_orders_customer_id    ON olist_orders_dataset(customer_id);
CREATE INDEX IF NOT EXISTS ix_orders_purchase_ts    ON olist_orders_dataset(order_purchase_timestamp);
CREATE INDEX IF NOT EXISTS ix_orders_status         ON olist_orders_dataset(order_status);

CREATE INDEX IF NOT EXISTS ix_items_product_id      ON olist_order_items_dataset(product_id);
CREATE INDEX IF NOT EXISTS ix_items_seller_id       ON olist_order_items_dataset(seller_id);
-- (order_id is covered by the composite primary key (order_id, order_item_id))

CREATE INDEX IF NOT EXISTS ix_customers_unique_id   ON olist_customers_dataset(customer_unique_id);
CREATE INDEX IF NOT EXISTS ix_customers_state       ON olist_customers_dataset(customer_state);

CREATE INDEX IF NOT EXISTS ix_payments_order_id     ON olist_order_payments_dataset(order_id);
CREATE INDEX IF NOT EXISTS ix_reviews_order_id      ON olist_order_reviews_dataset(order_id);

ANALYZE;


/* =====================================================================
   5. BI VIEWS
      Drop in reverse dependency order, then rebuild.
   ===================================================================== */

DROP VIEW IF EXISTS bi_fact_sales          CASCADE;
DROP VIEW IF EXISTS bi_fact_order          CASCADE;
DROP VIEW IF EXISTS bi_payments_order      CASCADE;
DROP VIEW IF EXISTS bi_fact_review_latest  CASCADE;
DROP VIEW IF EXISTS bi_dim_product         CASCADE;

-- 5.1 Product dimension. Grain: one row per product.
CREATE VIEW bi_dim_product AS
SELECT
    p.product_id,
    COALESCE(t.product_category_name_english, p.product_category_name, 'unknown') AS category,
    p.product_weight_g,
    p.product_length_cm,
    p.product_height_cm,
    p.product_width_cm,
    (p.product_length_cm * p.product_height_cm * p.product_width_cm) AS volume_cm3
FROM olist_products_dataset p
LEFT JOIN product_category_name_translation t
       ON t.product_category_name = p.product_category_name;

-- 5.2 Latest review per order. Grain: one row per order.
--     Tie-break added so the result is deterministic.
CREATE VIEW bi_fact_review_latest AS
SELECT DISTINCT ON (r.order_id)
    r.order_id,
    r.review_score,
    r.review_creation_date,
    r.review_answer_timestamp
FROM olist_order_reviews_dataset r
ORDER BY r.order_id,
         r.review_creation_date   DESC NULLS LAST,
         r.review_answer_timestamp DESC NULLS LAST,
         r.review_id;

-- 5.3 Payments rolled up. Grain: one row per order.
CREATE VIEW bi_payments_order AS
SELECT
    op.order_id,
    SUM(op.payment_value)                                                     AS order_payment_value,
    MAX(op.payment_installments)                                              AS order_payment_installments,
    (ARRAY_AGG(op.payment_type ORDER BY op.payment_value DESC NULLS LAST))[1] AS order_payment_type
FROM olist_order_payments_dataset op
GROUP BY op.order_id;

-- 5.4 Order fact. Grain: one row per order (including orders with no items).
--     Conventions:
--       is_late = 1 only for delivered orders with a delivery date and
--                 delivered_date > estimated_date (DATE comparison).
--       days_vs_estimate: positive = late, negative = early.
--       Stage columns are NULL unless the dates are present and logical.
CREATE VIEW bi_fact_order AS
SELECT
    o.order_id,
    o.customer_id,
    o.order_status,
    o.order_purchase_timestamp::date                          AS purchase_date,
    date_trunc('month', o.order_purchase_timestamp)::date     AS purchase_month,
    o.order_delivered_carrier_date::date                      AS carrier_date,
    o.order_delivered_customer_date::date                     AS delivered_date,
    o.order_estimated_delivery_date::date                     AS estimated_date,

    -- total lead time (purchase -> customer)
    CASE WHEN o.order_status = 'delivered'
          AND o.order_delivered_customer_date IS NOT NULL
         THEN o.order_delivered_customer_date::date - o.order_purchase_timestamp::date
    END                                                       AS delivery_days,

    -- stage 1: seller handling (purchase -> handed to carrier)
    CASE WHEN o.order_status = 'delivered'
          AND o.order_delivered_carrier_date IS NOT NULL
          AND o.order_delivered_carrier_date >= o.order_purchase_timestamp
         THEN o.order_delivered_carrier_date::date - o.order_purchase_timestamp::date
    END                                                       AS seller_processing_days,

    -- stage 2: carrier transit (carrier pickup -> customer)
    CASE WHEN o.order_status = 'delivered'
          AND o.order_delivered_carrier_date  IS NOT NULL
          AND o.order_delivered_customer_date IS NOT NULL
          AND o.order_delivered_customer_date >= o.order_delivered_carrier_date
         THEN o.order_delivered_customer_date::date - o.order_delivered_carrier_date::date
    END                                                       AS carrier_transit_days,

    -- delay against the promise
    CASE WHEN o.order_status = 'delivered'
          AND o.order_delivered_customer_date IS NOT NULL
          AND o.order_estimated_delivery_date IS NOT NULL
         THEN o.order_delivered_customer_date::date - o.order_estimated_delivery_date::date
    END                                                       AS days_vs_estimate,

    CASE WHEN o.order_status = 'delivered'
          AND o.order_delivered_customer_date IS NOT NULL
          AND o.order_estimated_delivery_date IS NOT NULL
          AND o.order_delivered_customer_date::date > o.order_estimated_delivery_date::date
         THEN 1 ELSE 0
    END                                                       AS is_late,

    r.review_score,                       -- one row per order, safe to join
    c.customer_unique_id,
    c.customer_city,
    c.customer_state
FROM olist_orders_dataset o
JOIN olist_customers_dataset c      ON c.customer_id = o.customer_id
LEFT JOIN bi_fact_review_latest r   ON r.order_id    = o.order_id;

-- 5.5 Sales fact (used by Power BI). Grain: one row per ORDER ITEM.
--     Every joined table below is ONE row per join key, so no fan-out.
--     payment_value and payment_installments are shown only on the first
--     item of each order so SUM / AVERAGE in DAX are correct.
--     (Caveat: payment by category then attributes the whole order's
--      payment to the first item's category.)
CREATE VIEW bi_fact_sales AS
SELECT
    oi.order_id,
    oi.order_item_id,
    oi.product_id,
    oi.seller_id,
    oi.shipping_limit_date::date              AS shipping_limit_date,
    oi.price,
    oi.freight_value,

    fo.customer_id,
    fo.customer_unique_id,
    fo.order_status,
    fo.purchase_date,
    fo.purchase_month,
    fo.carrier_date,
    fo.delivered_date,
    fo.estimated_date,
    fo.delivery_days,
    fo.seller_processing_days,
    fo.carrier_transit_days,
    fo.days_vs_estimate,
    fo.is_late,
    fo.customer_city,
    fo.customer_state,

    dp.category,
    fo.review_score,                          -- order-level, repeated per item

    po.order_payment_type                     AS payment_type,
    CASE WHEN oi.order_item_id = 1 THEN po.order_payment_installments END AS payment_installments,
    CASE WHEN oi.order_item_id = 1 THEN po.order_payment_value        END AS payment_value,

    s.seller_city,
    s.seller_state
FROM olist_order_items_dataset oi
JOIN      bi_fact_order            fo ON fo.order_id   = oi.order_id
LEFT JOIN bi_dim_product           dp ON dp.product_id = oi.product_id
LEFT JOIN bi_payments_order        po ON po.order_id   = oi.order_id
LEFT JOIN olist_sellers_dataset    s  ON s.seller_id   = oi.seller_id;


/* =====================================================================
   6. VALIDATION - run these and check every row says OK
   ===================================================================== */

-- 6.1 Reconciliation: view must equal source.
SELECT
    (SELECT COUNT(*)              FROM olist_order_items_dataset) AS source_items,
    (SELECT COUNT(*)              FROM bi_fact_sales)             AS view_items,
    (SELECT SUM(price)            FROM olist_order_items_dataset) AS source_revenue,
    (SELECT SUM(price)            FROM bi_fact_sales)             AS view_revenue,
    (SELECT SUM(freight_value)    FROM olist_order_items_dataset) AS source_freight,
    (SELECT SUM(freight_value)    FROM bi_fact_sales)             AS view_freight,
    (SELECT COUNT(DISTINCT order_id) FROM olist_order_items_dataset) AS source_orders_with_items,
    (SELECT COUNT(DISTINCT order_id) FROM bi_fact_sales)             AS view_orders,
    CASE WHEN (SELECT COUNT(*)   FROM olist_order_items_dataset) = (SELECT COUNT(*)   FROM bi_fact_sales)
          AND (SELECT SUM(price) FROM olist_order_items_dataset) = (SELECT SUM(price) FROM bi_fact_sales)
         THEN 'OK' ELSE 'FAN-OUT PROBLEM' END                     AS status;
-- Expected for the public dataset: 112,650 items; ~R$13,591,643.70 revenue;
-- 98,666 orders with items; 99,441 orders in the orders table.

-- 6.2 Payment value must reconcile to the payments table (for orders with items).
SELECT
    (SELECT SUM(payment_value) FROM olist_order_payments_dataset
      WHERE order_id IN (SELECT DISTINCT order_id FROM olist_order_items_dataset)) AS source_payments,
    (SELECT SUM(payment_value) FROM bi_fact_sales)                                  AS view_payments;

-- 6.3 Grain checks: each must return 0 rows.
SELECT order_id, COUNT(*) FROM bi_fact_order         GROUP BY order_id HAVING COUNT(*) > 1;
SELECT order_id, COUNT(*) FROM bi_fact_review_latest GROUP BY order_id HAVING COUNT(*) > 1;
SELECT order_id, COUNT(*) FROM bi_payments_order     GROUP BY order_id HAVING COUNT(*) > 1;
SELECT order_id, order_item_id, COUNT(*) FROM bi_fact_sales
GROUP BY order_id, order_item_id HAVING COUNT(*) > 1;

-- 6.4 Data quality log (how many rows have each issue).
SELECT
    COUNT(*) FILTER (WHERE order_status = 'delivered' AND order_delivered_customer_date IS NULL) AS delivered_no_date,
    COUNT(*) FILTER (WHERE order_delivered_customer_date < order_purchase_timestamp)             AS delivered_before_purchase,
    COUNT(*) FILTER (WHERE order_delivered_carrier_date  < order_purchase_timestamp)             AS carrier_before_purchase,
    COUNT(*) FILTER (WHERE order_delivered_customer_date < order_delivered_carrier_date)         AS customer_before_carrier,
    COUNT(*) FILTER (WHERE order_estimated_delivery_date IS NULL)                                AS no_estimate,
    COUNT(*) FILTER (WHERE order_status <> 'delivered')                                          AS not_delivered
FROM olist_orders_dataset;

-- 6.5 Orders with no items (explains 99,441 vs 98,666).
SELECT order_status, COUNT(*) AS orders
FROM olist_orders_dataset o
WHERE NOT EXISTS (SELECT 1 FROM olist_order_items_dataset i WHERE i.order_id = o.order_id)
GROUP BY order_status ORDER BY orders DESC;

-- 6.6 Orders with more than one review.
SELECT COUNT(*) AS orders_with_multiple_reviews
FROM (SELECT order_id FROM olist_order_reviews_dataset GROUP BY order_id HAVING COUNT(*) > 1) x;


/* =====================================================================
   7. ANALYSIS QUERIES
   ===================================================================== */

-- 7.1 Headline KPIs
SELECT
    ROUND(SUM(price), 2)                                   AS revenue,
    ROUND(SUM(freight_value), 2)                           AS freight,
    ROUND(SUM(price + freight_value), 2)                   AS gmv,
    COUNT(DISTINCT order_id)                               AS orders,
    COUNT(DISTINCT customer_unique_id)                     AS customers,
    ROUND(SUM(price) / COUNT(DISTINCT order_id), 2)        AS aov,
    ROUND(COUNT(*)::numeric / COUNT(DISTINCT order_id), 2) AS items_per_order
FROM bi_fact_sales;

-- 7.2 On-time % (order level, delivered only)
SELECT
    COUNT(*)                                            AS delivered_orders,
    SUM(is_late)                                        AS late_orders,
    ROUND(100.0 * (COUNT(*) - SUM(is_late)) / COUNT(*), 2) AS on_time_pct,
    ROUND(100.0 * SUM(is_late) / COUNT(*), 2)           AS late_pct
FROM bi_fact_order
WHERE order_status = 'delivered' AND delivered_date IS NOT NULL
  AND order_id IN (SELECT order_id FROM olist_order_items_dataset);

-- 7.3 Review score: late vs on-time (ORDER level, not item weighted)
SELECT
    CASE WHEN is_late = 1 THEN 'Late' ELSE 'On time' END AS delivery_status,
    COUNT(*)                          AS orders,
    ROUND(AVG(review_score), 2)       AS avg_review_score
FROM bi_fact_order
WHERE order_status = 'delivered' AND delivered_date IS NOT NULL
  AND review_score IS NOT NULL
GROUP BY is_late
ORDER BY is_late;

-- 7.4 Review score by how many days late (shows dose-response)
SELECT
    CASE
        WHEN days_vs_estimate <= 0  THEN '0 On time / early'
        WHEN days_vs_estimate <= 3  THEN '1 Late 1-3 days'
        WHEN days_vs_estimate <= 7  THEN '2 Late 4-7 days'
        WHEN days_vs_estimate <= 14 THEN '3 Late 8-14 days'
        ELSE                             '4 Late 15+ days'
    END AS lateness_bucket,
    COUNT(*)                    AS orders,
    ROUND(AVG(review_score), 2) AS avg_review_score
FROM bi_fact_order
WHERE order_status = 'delivered' AND days_vs_estimate IS NOT NULL AND review_score IS NOT NULL
GROUP BY 1 ORDER BY 1;

-- 7.5 Late % and average delivery days by customer state
SELECT
    customer_state,
    COUNT(*)                                   AS delivered_orders,
    ROUND(100.0 * SUM(is_late) / COUNT(*), 2)  AS late_pct,
    ROUND(AVG(delivery_days), 1)               AS avg_delivery_days,
    ROUND(AVG(days_vs_estimate) FILTER (WHERE is_late = 1), 1) AS avg_days_late_when_late
FROM bi_fact_order
WHERE order_status = 'delivered' AND delivered_date IS NOT NULL
GROUP BY customer_state
ORDER BY late_pct DESC;

-- 7.6 Stage split: seller handling vs carrier transit (late vs on-time)
SELECT
    CASE WHEN is_late = 1 THEN 'Late' ELSE 'On time' END AS delivery_status,
    COUNT(*)                                  AS orders,
    ROUND(AVG(seller_processing_days), 1)     AS avg_seller_processing_days,
    ROUND(AVG(carrier_transit_days), 1)       AS avg_carrier_transit_days,
    ROUND(AVG(delivery_days), 1)              AS avg_total_days
FROM bi_fact_order
WHERE order_status = 'delivered' AND delivered_date IS NOT NULL
  AND seller_processing_days IS NOT NULL AND carrier_transit_days IS NOT NULL
GROUP BY is_late ORDER BY is_late;

-- 7.7 Severely late share (more than 7 days late)
SELECT
    COUNT(*) FILTER (WHERE days_vs_estimate > 7)  AS severely_late_orders,
    ROUND(100.0 * COUNT(*) FILTER (WHERE days_vs_estimate > 7) / COUNT(*), 2) AS severely_late_pct,
    MAX(days_vs_estimate)                          AS max_days_late
FROM bi_fact_order
WHERE order_status = 'delivered' AND days_vs_estimate IS NOT NULL;

-- 7.8 Seller late rate (sellers with at least 30 delivered orders)
SELECT
    seller_id,
    seller_state,
    COUNT(DISTINCT order_id)                                   AS orders,
    ROUND(100.0 * COUNT(DISTINCT order_id) FILTER (WHERE is_late = 1)
          / COUNT(DISTINCT order_id), 2)                       AS late_pct,
    ROUND(AVG(seller_processing_days), 1)                      AS avg_processing_days
FROM bi_fact_sales
WHERE order_status = 'delivered' AND delivered_date IS NOT NULL
GROUP BY seller_id, seller_state
HAVING COUNT(DISTINCT order_id) >= 30
ORDER BY late_pct DESC
LIMIT 20;

-- 7.9 Monthly revenue and month-over-month growth
WITH monthly AS (
    SELECT purchase_month, SUM(price) AS revenue, COUNT(DISTINCT order_id) AS orders
    FROM bi_fact_sales
    GROUP BY purchase_month
)
SELECT
    purchase_month,
    ROUND(revenue, 2) AS revenue,
    orders,
    ROUND(100.0 * (revenue - LAG(revenue) OVER (ORDER BY purchase_month))
          / NULLIF(LAG(revenue) OVER (ORDER BY purchase_month), 0), 1) AS mom_pct
FROM monthly
ORDER BY purchase_month;

-- 7.10 Same-period comparison: Jan-Aug 2018 vs Jan-Aug 2017
SELECT
    ROUND(SUM(price) FILTER (WHERE purchase_date BETWEEN '2017-01-01' AND '2017-08-31'), 2) AS rev_jan_aug_2017,
    ROUND(SUM(price) FILTER (WHERE purchase_date BETWEEN '2018-01-01' AND '2018-08-31'), 2) AS rev_jan_aug_2018,
    ROUND(100.0 * (
        SUM(price) FILTER (WHERE purchase_date BETWEEN '2018-01-01' AND '2018-08-31')
      / SUM(price) FILTER (WHERE purchase_date BETWEEN '2017-01-01' AND '2017-08-31') - 1), 1) AS growth_pct
FROM bi_fact_sales;

-- 7.11 Top categories by revenue, with share and average review
SELECT
    category,
    ROUND(SUM(price), 2)                                   AS revenue,
    ROUND(100.0 * SUM(price) / SUM(SUM(price)) OVER (), 2) AS revenue_share_pct,
    COUNT(DISTINCT order_id)                               AS orders,
    ROUND(AVG(review_score), 2)                            AS avg_review_item_weighted
FROM bi_fact_sales
GROUP BY category
ORDER BY revenue DESC
LIMIT 10;

-- 7.12 Revenue by customer state, with customers for normalisation
SELECT
    customer_state,
    ROUND(SUM(price), 2)                   AS revenue,
    COUNT(DISTINCT customer_unique_id)     AS customers,
    ROUND(SUM(price) / COUNT(DISTINCT customer_unique_id), 2) AS revenue_per_customer
FROM bi_fact_sales
GROUP BY customer_state
ORDER BY revenue DESC;

-- 7.13 Payment mix (order level, from the one-row-per-order view)
SELECT
    order_payment_type,
    COUNT(*)                                          AS orders,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS order_share_pct,
    ROUND(SUM(order_payment_value), 2)                AS payment_value,
    ROUND(AVG(order_payment_installments), 2)         AS avg_installments
FROM bi_payments_order
GROUP BY order_payment_type
ORDER BY orders DESC;

-- 7.14 Repeat customers
WITH c AS (
    SELECT customer_unique_id, COUNT(DISTINCT order_id) AS orders
    FROM bi_fact_sales
    GROUP BY customer_unique_id
)
SELECT
    COUNT(*)                                          AS customers,
    COUNT(*) FILTER (WHERE orders > 1)                AS repeat_customers,
    ROUND(100.0 * COUNT(*) FILTER (WHERE orders > 1) / COUNT(*), 2) AS repeat_pct
FROM c;

-- 7.15 Does a late FIRST order reduce repeat purchase?
WITH ordered AS (
    SELECT
        customer_unique_id, order_id, is_late, purchase_date,
        ROW_NUMBER() OVER (PARTITION BY customer_unique_id ORDER BY purchase_date, order_id) AS rn,
        COUNT(*)     OVER (PARTITION BY customer_unique_id)                                  AS total_orders
    FROM bi_fact_order
    WHERE order_status = 'delivered' AND delivered_date IS NOT NULL
)
SELECT
    CASE WHEN is_late = 1 THEN 'First order late' ELSE 'First order on time' END AS first_order,
    COUNT(*)                                                       AS customers,
    ROUND(100.0 * COUNT(*) FILTER (WHERE total_orders > 1) / COUNT(*), 2) AS repeat_pct
FROM ordered
WHERE rn = 1
GROUP BY is_late;

-- 7.16 Median vs average delivery days (outliers)
SELECT
    ROUND(AVG(delivery_days), 1)                                         AS avg_days,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY delivery_days)           AS median_days,
    PERCENTILE_CONT(0.9) WITHIN GROUP (ORDER BY delivery_days)           AS p90_days,
    MAX(delivery_days)                                                   AS max_days
FROM bi_fact_order
WHERE order_status = 'delivered' AND delivery_days IS NOT NULL;

-- 7.17 Seller revenue concentration (top 10% of sellers' share of revenue)
WITH s AS (
    SELECT seller_id, SUM(price) AS revenue,
           NTILE(10) OVER (ORDER BY SUM(price) DESC) AS decile
    FROM bi_fact_sales
    GROUP BY seller_id
)
SELECT
    ROUND(100.0 * SUM(revenue) FILTER (WHERE decile = 1) / SUM(revenue), 1) AS top_10pct_sellers_share
FROM s;
