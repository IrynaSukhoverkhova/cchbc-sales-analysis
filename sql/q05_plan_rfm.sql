-- Бізнес-питання 5. Які клієнти не виконують план продажів?
-- Google BigQuery, датасет cchbc_project. Номери запитів відповідають додатку А звіту.

-- ======================================================================
-- А26. Питання 5: виконання плану за каналами
-- ======================================================================
WITH fact AS (
  SELECT
    FORMAT_DATE('%Y-%m', o.order_date) AS month,
    o.customer_id,
    pr.category,
    SUM(o.cases_ordered) AS fact_cases
  FROM `cchbc_project.orders_clean` AS o
  JOIN `cchbc_project.products` AS pr USING (sku_id)
  GROUP BY month, o.customer_id, pr.category
),

plan_fact AS (
  SELECT
    p.month,
    p.customer_id,
    p.category,
    p.plan_cases,
    COALESCE(f.fact_cases, 0) AS fact_cases
  FROM `cchbc_project.sales_plan_monthly` AS p
  LEFT JOIN fact AS f USING (month, customer_id, category)
  WHERE p.month LIKE '2026%'
)

SELECT
  c.channel,
  SUM(pf.plan_cases) AS plan_cases,
  SUM(pf.fact_cases) AS fact_cases,
  ROUND(SUM(pf.fact_cases) / SUM(pf.plan_cases) * 100, 1) AS plan_completion_pct
FROM plan_fact AS pf
JOIN `cchbc_project.customers` AS c USING (customer_id)
GROUP BY c.channel
ORDER BY plan_completion_pct;

-- ======================================================================
-- А27. Питання 5: виконання плану за категоріями (блоки WITH — як в А26)
-- ======================================================================
SELECT
  pf.category,
  SUM(pf.plan_cases) AS plan_cases,
  SUM(pf.fact_cases) AS fact_cases,
  ROUND(SUM(pf.fact_cases) / SUM(pf.plan_cases) * 100, 1) AS plan_completion_pct
FROM plan_fact AS pf
GROUP BY pf.category
ORDER BY plan_completion_pct;

-- ======================================================================
-- А28. Питання 5: 10 клієнтів з найнижчим виконанням плану (блоки WITH — як в А26)
-- ======================================================================
SELECT
  c.customer_name,
  c.channel,
  c.macro_region,
  c.contract_end,
  SUM(pf.plan_cases) AS plan_cases,
  SUM(pf.fact_cases) AS fact_cases,
  ROUND(SUM(pf.fact_cases) / SUM(pf.plan_cases) * 100, 1) AS plan_completion_pct
FROM plan_fact AS pf
JOIN `cchbc_project.customers` AS c USING (customer_id)
GROUP BY c.customer_name, c.channel, c.macro_region, c.contract_end
ORDER BY plan_completion_pct
LIMIT 10;

-- ======================================================================
-- А29. Питання 5: RFM-сегментація (створення таблиці rfm)
-- ======================================================================
CREATE OR REPLACE TABLE `cchbc_project.rfm` AS
WITH
last_order AS (
  SELECT customer_id, MAX(order_date) AS last_order_date
  FROM `cchbc_project.orders_clean`
  GROUP BY customer_id
),

year_2026 AS (
  SELECT
    customer_id,
    COUNT(DISTINCT order_id) AS frequency,
    SUM(net_revenue_uah)     AS monetary
  FROM `cchbc_project.orders_clean`
  WHERE EXTRACT(YEAR FROM order_date) = 2026
  GROUP BY customer_id
),

base AS (
  SELECT
    c.customer_id, c.customer_name, c.channel, c.macro_region, c.contract_end,
    DATE_DIFF(DATE '2026-12-31', l.last_order_date, DAY) AS recency_days,
    COALESCE(y.frequency, 0) AS frequency,
    COALESCE(y.monetary, 0)  AS monetary
  FROM `cchbc_project.customers` AS c
  LEFT JOIN last_order AS l USING (customer_id)
  LEFT JOIN year_2026  AS y USING (customer_id)
),

scored AS (
  SELECT
    *,
    CASE
      WHEN recency_days <= 14 THEN 4
      WHEN recency_days <= 30 THEN 3
      WHEN recency_days <= 90 THEN 2
      ELSE 1
    END AS r_score,
    NTILE(4) OVER (ORDER BY frequency, customer_id) AS f_score,
    NTILE(4) OVER (ORDER BY monetary, customer_id) AS m_score
  FROM base
)

SELECT
  *,
  CASE
    WHEN r_score = 1 THEN 'Втрачені'
    WHEN r_score = 2 THEN 'Під загрозою'
    WHEN f_score >= 3 AND m_score >= 3 THEN 'Ключові'
    WHEN m_score >= 3 THEN 'Великі, рідкісні'
    ELSE 'Дрібні активні'
  END AS segment
FROM scored;

-- ======================================================================
-- А30. Питання 5: зведення RFM за сегментами
-- ======================================================================
WITH med AS (
  SELECT DISTINCT
    segment,
    PERCENTILE_CONT(recency_days, 0.5) OVER (PARTITION BY segment) AS median_recency
  FROM `cchbc_project.rfm`
)
SELECT
  r.segment,
  COUNT(*) AS customers,
  ROUND(SUM(r.monetary) / 1e6, 1) AS revenue_2026_mln,
  ROUND(SUM(r.monetary) / SUM(SUM(r.monetary)) OVER () * 100, 1) AS revenue_share_pct,
  ROUND(ANY_VALUE(m.median_recency)) AS median_recency_days
FROM `cchbc_project.rfm` AS r
JOIN med AS m USING (segment)
GROUP BY r.segment
ORDER BY revenue_2026_mln DESC;
