-- Бізнес-питання 14. Наскільки стабільний попит на кожен SKU? (XYZ-аналіз)
-- Google BigQuery, датасет cchbc_project. Номери запитів відповідають додатку А звіту.

-- ======================================================================
-- А63. Питання 14: «сирий» коефіцієнт варіації попиту за SKU
-- ======================================================================
WITH monthly AS (
  SELECT
    o.sku_id,
    p.product_name,
    p.category,
    FORMAT_DATE('%Y-%m', o.order_date) AS ym,
    SUM(o.cases_ordered) AS cases
  FROM `cchbc_project.orders_clean` AS o
  JOIN `cchbc_project.products` AS p USING (sku_id)
  WHERE o.order_date < '2026-09-01'
    AND DATE_TRUNC(o.order_date, MONTH) > DATE_TRUNC(p.launch_date, MONTH)
  GROUP BY o.sku_id, p.product_name, p.category, ym
)
SELECT
  sku_id,
  product_name,
  category,
  COUNT(*) AS n_months,
  ROUND(AVG(cases)) AS avg_cases_month,
  ROUND(STDDEV_SAMP(cases) / AVG(cases) * 100, 1) AS cv_raw_pct,
  CASE
    WHEN STDDEV_SAMP(cases) / AVG(cases) <= 0.10 THEN 'X'
    WHEN STDDEV_SAMP(cases) / AVG(cases) <= 0.25 THEN 'Y'
    ELSE 'Z'
  END AS xyz_raw
FROM monthly
GROUP BY sku_id, product_name, category
ORDER BY cv_raw_pct;

-- ======================================================================
-- А64. Питання 14: CV без сезонності та матриця ABC/XYZ
-- ======================================================================
WITH monthly AS (
  SELECT
    o.sku_id,
    p.product_name,
    p.category,
    FORMAT_DATE('%Y-%m', o.order_date) AS ym,
    EXTRACT(MONTH FROM o.order_date) AS moy,
    SUM(o.cases_ordered) AS cases
  FROM `cchbc_project.orders_clean` AS o
  JOIN `cchbc_project.products` AS p USING (sku_id)
  WHERE o.order_date < '2026-09-01'
    AND DATE_TRUNC(o.order_date, MONTH) > DATE_TRUNC(p.launch_date, MONTH)
  GROUP BY o.sku_id, p.product_name, p.category, ym, moy
),
cat_month AS (
  SELECT category, ym, moy, SUM(cases) AS cat_cases
  FROM monthly
  GROUP BY category, ym, moy
),
seasonal_index AS (
  SELECT category, moy, AVG(rel) AS si
  FROM (
    SELECT
      category,
      moy,
      cat_cases / AVG(cat_cases) OVER (PARTITION BY category) AS rel
    FROM cat_month
  )
  GROUP BY category, moy
),
xyz AS (
  SELECT
    m.sku_id,
    m.product_name,
    m.category,
    ROUND(STDDEV_SAMP(m.cases) / AVG(m.cases) * 100, 1) AS cv_raw_pct,
    ROUND(STDDEV_SAMP(m.cases / s.si) / AVG(m.cases / s.si) * 100, 1) AS cv_adj_pct
  FROM monthly AS m
  JOIN seasonal_index AS s USING (category, moy)
  GROUP BY m.sku_id, m.product_name, m.category
),
abc AS (
  SELECT
    sku_id,
    SUM(SUM(net_revenue_uah)) OVER (ORDER BY SUM(net_revenue_uah) DESC)
      / SUM(SUM(net_revenue_uah)) OVER () AS cum_share
  FROM `cchbc_project.orders_clean`
  WHERE EXTRACT(YEAR FROM order_date) = 2026
  GROUP BY sku_id
)
SELECT
  x.*,
  CASE WHEN a.cum_share <= 0.80 THEN 'A' WHEN a.cum_share <= 0.95 THEN 'B' ELSE 'C' END AS abc,
  CASE WHEN x.cv_adj_pct <= 10 THEN 'X' WHEN x.cv_adj_pct <= 25 THEN 'Y' ELSE 'Z' END AS xyz
FROM xyz AS x
JOIN abc AS a USING (sku_id)
ORDER BY abc, x.cv_adj_pct;
