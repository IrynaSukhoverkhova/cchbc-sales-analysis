-- Дослідження orders_raw та очищення (orders_clean)
-- Google BigQuery, датасет cchbc_project. Номери запитів відповідають додатку А звіту.

-- ======================================================================
-- А0. Об'єднання orders_raw з даними за листопад і грудень 2026 року
-- ======================================================================
CREATE OR REPLACE TABLE `cchbc_project.orders_raw` AS
SELECT order_id, order_date, customer_id, warehouse_id, sku_id, channel,
       cases_ordered, cases_delivered, volume_liters, list_price_case_uah, discount_pct,
       promo_flag, CAST(promo_id AS STRING) AS promo_id,
       gross_revenue_uah, net_revenue_uah, cogs_uah, logistics_cost_uah, gross_profit_uah,
       requested_delivery_date, actual_delivery_date, delivery_status
FROM `cchbc_project.orders_raw`
UNION ALL
SELECT order_id, order_date, customer_id, warehouse_id, sku_id, channel,
       cases_ordered, cases_delivered, volume_liters, list_price_case_uah, discount_pct,
       promo_flag, CAST(promo_id AS STRING) AS promo_id,
       gross_revenue_uah, net_revenue_uah, cogs_uah, logistics_cost_uah, gross_profit_uah,
       requested_delivery_date, actual_delivery_date, delivery_status
FROM `cchbc_project.orders_2026_11`
UNION ALL
SELECT order_id, order_date, customer_id, warehouse_id, sku_id, channel,
       cases_ordered, cases_delivered, volume_liters, list_price_case_uah, discount_pct,
       promo_flag, CAST(promo_id AS STRING) AS promo_id,
       gross_revenue_uah, net_revenue_uah, cogs_uah, logistics_cost_uah, gross_profit_uah,
       requested_delivery_date, actual_delivery_date, delivery_status
FROM `cchbc_project.orders_2026_12`;

-- ======================================================================
-- А1. Кількість рядків і унікальних замовлень
-- ======================================================================
SELECT
  COUNT(*) AS total_rows,
  COUNT(DISTINCT order_id) AS unique_orders
FROM `cchbc_project.orders_raw`;

-- ======================================================================
-- А2. Мінімум, максимум, середнє та медіана cases_ordered
-- ======================================================================
SELECT
  MIN(cases_ordered) AS min_cases,
  MAX(cases_ordered) AS max_cases,
  ROUND(AVG(cases_ordered), 1) AS avg_cases,
  APPROX_QUANTILES(cases_ordered, 100)[OFFSET(50)] AS median_cases
FROM `cchbc_project.orders_raw`;

-- ======================================================================
-- А3. Від'ємні значення та фіксований поріг
-- ======================================================================
SELECT
  COUNTIF(cases_ordered < 0) AS negative_rows,
  COUNTIF(cases_ordered > 10000) AS huge_rows
FROM `cchbc_project.orders_raw`;

-- ======================================================================
-- А4. Викиди: порівняння замовленого з поставленим
-- ======================================================================
-- усі підозрілі рядки
SELECT
  COUNTIF(cases_ordered > 20 * cases_delivered
          AND cases_delivered > 0) AS suspicious_rows
FROM `cchbc_project.orders_raw`;

-- лише помилки введення (зайві два нулі)
SELECT
  COUNTIF(cases_ordered > 20 * cases_delivered
          AND cases_delivered > 0
          AND MOD(cases_ordered, 100) = 0) AS typo_rows
FROM `cchbc_project.orders_raw`;

-- перегляд підозрілих рядків
SELECT order_id, order_date, sku_id, cases_ordered, cases_delivered, delivery_status
FROM `cchbc_project.orders_raw`
WHERE cases_ordered > 20 * cases_delivered AND cases_delivered > 0
ORDER BY cases_ordered DESC;

-- ======================================================================
-- А5. Варіанти написання каналу
-- ======================================================================
SELECT
  channel,
  COUNT(*) AS rows_count
FROM `cchbc_project.orders_raw`
GROUP BY channel
ORDER BY rows_count DESC;

-- ======================================================================
-- А6. Пропущені значення
-- ======================================================================
SELECT
  COUNTIF(discount_pct IS NULL)         AS missing_discount,
  COUNTIF(net_revenue_uah IS NULL)      AS missing_net_revenue,
  COUNTIF(logistics_cost_uah IS NULL)   AS missing_logistics,
  COUNTIF(delivery_status IS NULL)      AS missing_status,
  COUNTIF(actual_delivery_date IS NULL) AS missing_delivery_date,
  COUNTIF(promo_id IS NULL)             AS missing_promo
FROM `cchbc_project.orders_raw`;

-- чи пропуски щось означають
SELECT
  COUNTIF(actual_delivery_date IS NULL)                                   AS missing_delivery_date,
  COUNTIF(delivery_status = 'Скасовано')                                  AS cancelled_rows,
  COUNTIF(actual_delivery_date IS NULL AND delivery_status = 'Скасовано') AS missing_and_cancelled,
  COUNTIF(promo_id IS NULL)                    AS missing_promo,
  COUNTIF(promo_flag = 0)                      AS no_promo_rows,
  COUNTIF(promo_id IS NULL AND promo_flag = 1) AS promo_without_id
FROM `cchbc_project.orders_raw`;

-- ======================================================================
-- А7. Повні дублікати
-- ======================================================================
SELECT
  (SELECT COUNT(*) FROM `cchbc_project.orders_raw`) -
  (SELECT COUNT(*) FROM (SELECT DISTINCT * FROM `cchbc_project.orders_raw`)) AS duplicate_rows;

-- ======================================================================
-- А8. Коди SKU, яких немає в довіднику
-- ======================================================================
SELECT
  COUNT(*) AS bad_sku_rows
FROM `cchbc_project.orders_raw` AS o
LEFT JOIN `cchbc_project.products` AS p
  ON o.sku_id = p.sku_id
WHERE p.sku_id IS NULL;

-- ======================================================================
-- А9. Очищення даних: створення orders_clean
-- ======================================================================
CREATE OR REPLACE TABLE `cchbc_project.orders_clean` AS
WITH
-- Крок 1: прибираємо повні дублікати
dedup AS (
  SELECT DISTINCT * FROM `cchbc_project.orders_raw`
),

-- Крок 2: коди SKU і знак кількості
step2 AS (
  SELECT * EXCEPT (sku_id, cases_ordered),
         UPPER(TRIM(sku_id)) AS sku_id,
         ABS(cases_ordered) AS cases_ordered
  FROM dedup
),

-- Крок 3: зайві два нулі
step3 AS (
  SELECT * EXCEPT (cases_ordered),
         CASE
           WHEN MOD(cases_ordered, 100) = 0
                AND ((cases_delivered > 0 AND cases_ordered > 20 * cases_delivered)
                     OR (cases_delivered = 0 AND cases_ordered >= 10000))
           THEN DIV(cases_ordered, 100)
           ELSE cases_ordered
         END AS cases_ordered
  FROM step2
),

-- Крок 4: канал з довідника клієнтів
step4 AS (
  SELECT o.* EXCEPT (channel),
         c.channel
  FROM step3 AS o
  LEFT JOIN `cchbc_project.customers` AS c USING (customer_id)
),

-- Крок 5а: знижка
step5a AS (
  SELECT * EXCEPT (discount_pct),
         COALESCE(
           discount_pct,
           ROUND(1 - SAFE_DIVIDE(net_revenue_uah, NULLIF(gross_revenue_uah, 0)), 3),
           ROUND(AVG(discount_pct) OVER (PARTITION BY channel), 3)
         ) AS discount_pct
  FROM step4
),

-- Крок 5б: виручка, логістика, статус доставки
step5b AS (
  SELECT * EXCEPT (net_revenue_uah, logistics_cost_uah, delivery_status),
         COALESCE(net_revenue_uah, ROUND(gross_revenue_uah * (1 - discount_pct), 2)) AS net_revenue_uah,
         COALESCE(logistics_cost_uah,
                  ROUND(COALESCE(net_revenue_uah, gross_revenue_uah * (1 - discount_pct))
                        - cogs_uah - gross_profit_uah, 2)) AS logistics_cost_uah,
         COALESCE(delivery_status,
           CASE
             WHEN actual_delivery_date IS NULL THEN 'Скасовано'
             WHEN cases_delivered = cases_ordered AND actual_delivery_date <= requested_delivery_date THEN 'Вчасно і повністю'
             WHEN cases_delivered = cases_ordered THEN 'Із запізненням'
             WHEN actual_delivery_date <= requested_delivery_date THEN 'Неповна поставка'
             ELSE 'Із запізненням і неповна'
           END) AS delivery_status
  FROM step5a
)

SELECT
  order_id, order_date, customer_id, warehouse_id, sku_id, channel,
  cases_ordered, cases_delivered, volume_liters,
  list_price_case_uah, discount_pct, promo_flag, promo_id,
  gross_revenue_uah, net_revenue_uah, cogs_uah, logistics_cost_uah, gross_profit_uah,
  requested_delivery_date, actual_delivery_date, delivery_status
FROM step5b;
