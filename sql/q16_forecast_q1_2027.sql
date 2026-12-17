-- Бізнес-питання 16. Якими будуть продажі в I кварталі 2027 року?
-- Google BigQuery, датасет cchbc_project. Номери запитів відповідають додатку А звіту.

-- ======================================================================
-- А69. Питання 16: перевірка методу прогнозу на листопаді–грудні 2026 року
-- ======================================================================
WITH monthly AS (
  SELECT
    FORMAT_DATE('%Y-%m', order_date) AS ym,
    SUM(volume_liters) / 1e6 AS vol_mln_l,
    SUM(net_revenue_uah) / 1e6 AS rev_mln
  FROM `cchbc_project.orders_clean`
  GROUP BY ym
),
growth AS (
  SELECT
    SUM(IF(ym BETWEEN '2026-01' AND '2026-08', vol_mln_l, 0))
      / SUM(IF(ym BETWEEN '2025-01' AND '2025-08', vol_mln_l, 0)) AS g_vol,
    SUM(IF(ym BETWEEN '2026-01' AND '2026-08', rev_mln, 0))
      / SUM(IF(ym BETWEEN '2025-01' AND '2025-08', rev_mln, 0)) AS g_rev
  FROM monthly
)
SELECT
  a.ym AS month,
  ROUND((g.g_vol - 1) * 100, 2) AS vol_growth_pct,
  ROUND(p.vol_mln_l * g.g_vol, 2) AS forecast_vol,
  ROUND(a.vol_mln_l, 2) AS actual_vol,
  ROUND((a.vol_mln_l / (p.vol_mln_l * g.g_vol) - 1) * 100, 1) AS vol_error_pct,
  ROUND((g.g_rev - 1) * 100, 2) AS rev_growth_pct,
  ROUND(p.rev_mln * g.g_rev, 1) AS forecast_rev,
  ROUND(a.rev_mln, 1) AS actual_rev,
  ROUND((a.rev_mln / (p.rev_mln * g.g_rev) - 1) * 100, 1) AS rev_error_pct
FROM monthly AS a
JOIN monthly AS p
  ON p.ym = FORMAT_DATE('%Y-%m', DATE_SUB(DATE(CONCAT(a.ym, '-01')), INTERVAL 1 YEAR))
CROSS JOIN growth AS g
WHERE a.ym IN ('2026-11', '2026-12')
ORDER BY month;

-- ======================================================================
-- А70. Питання 16: прогноз на I квартал 2027 року
-- ======================================================================
WITH monthly AS (
  SELECT
    FORMAT_DATE('%Y-%m', order_date) AS ym,
    SUM(volume_liters) / 1e6 AS vol_mln_l,
    SUM(net_revenue_uah) / 1e6 AS rev_mln
  FROM `cchbc_project.orders_clean`
  GROUP BY ym
),
growth AS (
  SELECT
    SUM(IF(ym BETWEEN '2026-01' AND '2026-08', vol_mln_l, 0))
      / SUM(IF(ym BETWEEN '2025-01' AND '2025-08', vol_mln_l, 0)) AS g_vol
  FROM monthly
),
forecast AS (
  SELECT
    REPLACE(m.ym, '2026', '2027') AS month,
    m.vol_mln_l AS vol_2026,
    m.rev_mln AS rev_2026,
    m.vol_mln_l * g.g_vol AS vol_2027,
    m.rev_mln / m.vol_mln_l AS price_per_l
  FROM monthly AS m
  CROSS JOIN growth AS g
  WHERE m.ym IN ('2026-01', '2026-02', '2026-03')
)
SELECT
  COALESCE(month, 'I квартал') AS month_label,
  ROUND(SUM(vol_2026), 2) AS vol_2026_mln_l,
  ROUND(SUM(vol_2027), 2) AS vol_2027_mln_l,
  ROUND(SUM(rev_2026), 1) AS rev_2026_mln,
  ROUND(SUM(vol_2027 * price_per_l), 1) AS rev_2027_price_0,
  ROUND(SUM(vol_2027 * price_per_l * 1.07), 1) AS rev_2027_price_7
FROM forecast
GROUP BY ROLLUP(month)
ORDER BY month_label;
