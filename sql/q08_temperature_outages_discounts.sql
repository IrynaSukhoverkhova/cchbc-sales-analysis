-- Бізнес-питання 8. Що впливає на продажі: температура, відключення світла, знижки?
-- Google BigQuery, датасет cchbc_project. Номери запитів відповідають додатку А звіту.

-- ======================================================================
-- А37. Питання 8: кореляція сирого обсягу з факторами
-- ======================================================================
WITH sales AS (
  SELECT
    FORMAT_DATE('%Y-%m', o.order_date) AS month,
    c.oblast,
    SUM(o.volume_liters) AS volume_l,
    SUM(o.net_revenue_uah) AS revenue,
    1 - SUM(o.net_revenue_uah) / SUM(o.gross_revenue_uah) AS discount
  FROM `cchbc_project.orders_clean` AS o
  JOIN `cchbc_project.customers` AS c USING (customer_id)
  GROUP BY month, c.oblast
),
joined AS (
  SELECT s.*, e.avg_temp_c, e.power_outage_hours
  FROM sales AS s
  JOIN `cchbc_project.external_factors_monthly` AS e
    ON s.month = e.month AND s.oblast = e.oblast
  WHERE s.month NOT IN ('2025-09', '2026-09', '2026-10', '2026-11')
)
SELECT
  COUNT(*) AS n_rows,
  ROUND(CORR(volume_l, avg_temp_c), 2) AS corr_temp,
  ROUND(CORR(volume_l, power_outage_hours), 2) AS corr_outages,
  ROUND(CORR(volume_l, discount), 2) AS corr_discount
FROM joined;

-- ======================================================================
-- А38. Питання 8: кореляція індексу обсягу з факторами
-- ======================================================================
WITH sales AS (
  SELECT
    FORMAT_DATE('%Y-%m', o.order_date) AS month,
    c.oblast,
    SUM(o.volume_liters) AS volume_l,
    1 - SUM(o.net_revenue_uah) / SUM(o.gross_revenue_uah) AS discount
  FROM `cchbc_project.orders_clean` AS o
  JOIN `cchbc_project.customers` AS c USING (customer_id)
  GROUP BY month, c.oblast
),
joined AS (
  SELECT s.*, e.avg_temp_c, e.power_outage_hours
  FROM sales AS s
  JOIN `cchbc_project.external_factors_monthly` AS e
    ON s.month = e.month AND s.oblast = e.oblast
  WHERE s.month NOT IN ('2025-09', '2026-09', '2026-10', '2026-11')
),
indexed AS (
  SELECT
    *,
    volume_l / AVG(volume_l) OVER (PARTITION BY oblast) * 100 AS volume_index
  FROM joined
)
SELECT
  ROUND(CORR(volume_index, avg_temp_c), 2) AS corr_temp,
  ROUND(CORR(volume_index, power_outage_hours), 2) AS corr_outages,
  ROUND(CORR(volume_index, discount), 2) AS corr_discount,
  ROUND(CORR(avg_temp_c, power_outage_hours), 2) AS corr_temp_outages,
  ROUND(CORR(avg_temp_c, discount), 2) AS corr_temp_discount
FROM indexed;

-- ======================================================================
-- А39. Питання 8: групи за температурою і нахил
-- ======================================================================
WITH sales AS (
  SELECT
    FORMAT_DATE('%Y-%m', o.order_date) AS month,
    c.oblast,
    SUM(o.volume_liters) AS volume_l,
    1 - SUM(o.net_revenue_uah) / SUM(o.gross_revenue_uah) AS discount
  FROM `cchbc_project.orders_clean` AS o
  JOIN `cchbc_project.customers` AS c USING (customer_id)
  GROUP BY month, c.oblast
),
joined AS (
  SELECT s.*, e.avg_temp_c, e.power_outage_hours
  FROM sales AS s
  JOIN `cchbc_project.external_factors_monthly` AS e
    ON s.month = e.month AND s.oblast = e.oblast
  WHERE s.month NOT IN ('2025-09', '2026-09', '2026-10', '2026-11')
),
indexed AS (
  SELECT
    *,
    volume_l / AVG(volume_l) OVER (PARTITION BY oblast) * 100 AS volume_index
  FROM joined
)
SELECT
  CASE
    WHEN avg_temp_c < 0 THEN '1) нижче 0°'
    WHEN avg_temp_c < 10 THEN '2) 0-10°'
    WHEN avg_temp_c < 20 THEN '3) 10-20°'
    ELSE '4) 20° і вище'
  END AS temp_group,
  COUNT(*) AS n_rows,
  ROUND(AVG(volume_index), 1) AS avg_volume_index,
  ROUND(AVG(avg_temp_c), 1) AS avg_temp,
  ROUND((SELECT COVAR_SAMP(avg_temp_c, volume_index) / VAR_SAMP(avg_temp_c) FROM indexed), 2) AS slope_per_degree
FROM indexed
GROUP BY temp_group
ORDER BY temp_group;

-- ======================================================================
-- А40. Питання 8: відключення світла взимку
-- ======================================================================
WITH sales AS (
  SELECT
    FORMAT_DATE('%Y-%m', o.order_date) AS month,
    c.oblast,
    SUM(o.volume_liters) AS volume_l,
    1 - SUM(o.net_revenue_uah) / SUM(o.gross_revenue_uah) AS discount
  FROM `cchbc_project.orders_clean` AS o
  JOIN `cchbc_project.customers` AS c USING (customer_id)
  GROUP BY month, c.oblast
),
joined AS (
  SELECT s.*, e.avg_temp_c, e.power_outage_hours
  FROM sales AS s
  JOIN `cchbc_project.external_factors_monthly` AS e
    ON s.month = e.month AND s.oblast = e.oblast
  WHERE s.month NOT IN ('2025-09', '2026-09', '2026-10', '2026-11')
),
indexed AS (
  SELECT
    *,
    volume_l / AVG(volume_l) OVER (PARTITION BY oblast) * 100 AS volume_index
  FROM joined
)
SELECT
  CASE
    WHEN power_outage_hours = 0 THEN '1) 0 год'
    WHEN power_outage_hours <= 20 THEN '2) 1-20 год'
    WHEN power_outage_hours <= 60 THEN '3) 21-60 год'
    ELSE '4) понад 60 год'
  END AS outage_group,
  COUNT(*) AS n_rows,
  ROUND(AVG(volume_index), 1) AS avg_volume_index,
  ROUND(AVG(avg_temp_c), 1) AS avg_temp
FROM indexed
WHERE SUBSTR(month, 6, 2) IN ('11', '12', '01', '02')
GROUP BY outage_group
ORDER BY outage_group;

-- ======================================================================
-- А41. Питання 8: знижки без ефекту сезону
-- ======================================================================
WITH sales AS (
  SELECT
    FORMAT_DATE('%Y-%m', o.order_date) AS month,
    c.oblast,
    SUM(o.volume_liters) AS volume_l,
    (1 - SUM(o.net_revenue_uah) / SUM(o.gross_revenue_uah)) * 100 AS discount_pct
  FROM `cchbc_project.orders_clean` AS o
  JOIN `cchbc_project.customers` AS c USING (customer_id)
  GROUP BY month, c.oblast
),
indexed AS (
  SELECT
    *,
    SUBSTR(month, 6, 2) AS month_num,
    volume_l / AVG(volume_l) OVER (PARTITION BY oblast) * 100 AS volume_index
  FROM sales
  WHERE month NOT IN ('2025-09', '2026-09', '2026-10', '2026-11')
),
deviations AS (
  SELECT
    *,
    volume_index - AVG(volume_index) OVER (PARTITION BY oblast, month_num) AS index_dev,
    discount_pct - AVG(discount_pct) OVER (PARTITION BY oblast, month_num) AS discount_dev
  FROM indexed
)
SELECT
  IF(discount_dev > 0, 'знижка вища за звичайну', 'знижка нижча за звичайну') AS discount_group,
  COUNT(*) AS n_rows,
  ROUND(AVG(discount_dev), 2) AS avg_discount_dev_pp,
  ROUND(AVG(index_dev), 1) AS avg_index_dev,
  ROUND((SELECT CORR(discount_dev, index_dev) FROM deviations), 2) AS corr_season_free
FROM deviations
GROUP BY discount_group;
