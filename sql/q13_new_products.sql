-- Бізнес-питання 13. Чи успішні нові продукти?
-- Google BigQuery, датасет cchbc_project. Номери запитів відповідають додатку А звіту.

-- ======================================================================
-- А61. Питання 13: виручка, маржа й охоплення нових SKU
-- ======================================================================
WITH new_skus AS (
  SELECT UPPER(TRIM(sku_id)) AS sku_id, product_name, launch_date
  FROM `cchbc_project.products`
  WHERE launch_date >= '2024-01-01'
)
SELECT
  n.product_name,
  n.launch_date,
  ROUND(SUM(IF(EXTRACT(YEAR FROM o.order_date) = 2024, o.net_revenue_uah, 0)) / 1e6, 1) AS revenue_2024_mln,
  ROUND(SUM(IF(EXTRACT(YEAR FROM o.order_date) = 2025, o.net_revenue_uah, 0)) / 1e6, 1) AS revenue_2025_mln,
  ROUND(SUM(IF(EXTRACT(YEAR FROM o.order_date) = 2026, o.net_revenue_uah, 0)) / 1e6, 1) AS revenue_2026_mln,
  ROUND(SUM(o.gross_profit_uah) / 1e6, 1) AS gp_total_mln,
  ROUND(SUM(o.gross_profit_uah) / SUM(o.net_revenue_uah) * 100, 1) AS gross_margin_pct,
  COUNT(DISTINCT IF(EXTRACT(YEAR FROM o.order_date) = 2026, o.customer_id, NULL)) AS customers_2026
FROM `cchbc_project.orders_clean` AS o
JOIN new_skus AS n USING (sku_id)
GROUP BY n.product_name, n.launch_date
ORDER BY revenue_2026_mln DESC;

-- ======================================================================
-- А62. Питання 13: обсяг старих і нових SKU за категоріями (січень-серпень)
-- ======================================================================
SELECT
  p.category,
  IF(p.launch_date >= '2024-01-01', 'нові SKU', 'старі SKU') AS sku_group,
  ROUND(SUM(IF(EXTRACT(YEAR FROM o.order_date) = 2024, o.volume_liters, 0)) / 1e6, 2) AS vol_2024_mln_l,
  ROUND(SUM(IF(EXTRACT(YEAR FROM o.order_date) = 2025, o.volume_liters, 0)) / 1e6, 2) AS vol_2025_mln_l,
  ROUND(SUM(IF(EXTRACT(YEAR FROM o.order_date) = 2026, o.volume_liters, 0)) / 1e6, 2) AS vol_2026_mln_l,
  ROUND((SAFE_DIVIDE(SUM(IF(EXTRACT(YEAR FROM o.order_date) = 2026, o.volume_liters, 0)),
                     SUM(IF(EXTRACT(YEAR FROM o.order_date) = 2025, o.volume_liters, 0))) - 1) * 100, 1) AS change_26_vs_25_pct
FROM `cchbc_project.orders_clean` AS o
JOIN `cchbc_project.products` AS p
  ON o.sku_id = UPPER(TRIM(p.sku_id))
WHERE EXTRACT(MONTH FROM o.order_date) <= 8
GROUP BY p.category, sku_group
ORDER BY p.category, sku_group;
