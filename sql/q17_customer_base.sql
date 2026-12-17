-- Бізнес-питання 17. Як змінюється клієнтська база?
-- Google BigQuery, датасет cchbc_project. Номери запитів відповідають додатку А звіту.

-- ======================================================================
-- А71. Питання 17: прихід і відтік клієнтів по роках
-- ======================================================================
WITH years AS (
  SELECT year FROM UNNEST([2024, 2025, 2026]) AS year
)
SELECT
  y.year,
  COUNTIF(c.contract_start < DATE(y.year, 1, 1)
          AND (c.contract_end IS NULL OR c.contract_end >= DATE(y.year, 1, 1))) AS active_start,
  COUNTIF(EXTRACT(YEAR FROM c.contract_start) = y.year) AS new_customers,
  COUNTIF(EXTRACT(YEAR FROM c.contract_end) = y.year) AS lost_customers,
  COUNTIF(c.contract_start <= DATE(y.year, 12, 31)
          AND (c.contract_end IS NULL OR c.contract_end > DATE(y.year, 12, 31))) AS active_end,
  ROUND(COUNTIF(EXTRACT(YEAR FROM c.contract_end) = y.year)
        / COUNTIF(c.contract_start < DATE(y.year, 1, 1)
                  AND (c.contract_end IS NULL OR c.contract_end >= DATE(y.year, 1, 1))) * 100, 1) AS churn_rate_pct
FROM years AS y
CROSS JOIN `cchbc_project.customers` AS c
GROUP BY y.year
ORDER BY y.year;

-- ======================================================================
-- А72. Питання 17: виручка нових клієнтів і тих, що пішли
-- ======================================================================
WITH flows AS (
  SELECT
    customer_id, channel, 'new' AS flow,
    EXTRACT(YEAR FROM contract_start) AS year,
    contract_start AS d_from,
    DATE_ADD(contract_start, INTERVAL 1 YEAR) AS d_to
  FROM `cchbc_project.customers`
  WHERE contract_start >= '2024-01-01'
  UNION ALL
  SELECT
    customer_id, channel, 'lost',
    EXTRACT(YEAR FROM contract_end),
    DATE_SUB(contract_end, INTERVAL 1 YEAR),
    contract_end
  FROM `cchbc_project.customers`
  WHERE contract_end IS NOT NULL
),
flow_revenue AS (
  SELECT
    f.customer_id, f.channel, f.flow, f.year,
    COALESCE(SUM(o.net_revenue_uah), 0) AS revenue_12m
  FROM flows AS f
  LEFT JOIN `cchbc_project.orders_clean` AS o
    ON o.customer_id = f.customer_id
   AND o.order_date >= f.d_from
   AND o.order_date < f.d_to
  GROUP BY f.customer_id, f.channel, f.flow, f.year
)
SELECT
  year,
  channel,
  COUNTIF(flow = 'new') AS n_new,
  ROUND(SUM(IF(flow = 'new', revenue_12m, 0)) / 1e6, 1) AS new_revenue_mln,
  COUNTIF(flow = 'lost') AS n_lost,
  ROUND(SUM(IF(flow = 'lost', revenue_12m, 0)) / 1e6, 1) AS lost_revenue_mln,
  ROUND((SUM(IF(flow = 'new', revenue_12m, 0)) - SUM(IF(flow = 'lost', revenue_12m, 0))) / 1e6, 1) AS net_mln
FROM flow_revenue
GROUP BY ROLLUP(year, channel)
HAVING year IS NOT NULL
ORDER BY year, channel NULLS FIRST;
