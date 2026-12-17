-- Бізнес-питання 18. Які SKU приносять найбільше прибутку, а не лише виручки?
-- Google BigQuery, датасет cchbc_project. Номери запитів відповідають додатку А звіту.

-- ======================================================================
-- А73. Питання 18: ABC за виручкою і за прибутком
-- ======================================================================
WITH sku AS (
  SELECT
    o.sku_id,
    p.product_name,
    p.category,
    SUM(o.net_revenue_uah) AS revenue,
    SUM(o.gross_profit_uah) AS gp
  FROM `cchbc_project.orders_clean` AS o
  JOIN `cchbc_project.products` AS p USING (sku_id)
  WHERE EXTRACT(YEAR FROM o.order_date) = 2026
  GROUP BY o.sku_id, p.product_name, p.category
),
ranked AS (
  SELECT
    *,
    SUM(revenue) OVER (ORDER BY revenue DESC, sku_id) / SUM(revenue) OVER () AS cum_rev,
    SUM(gp) OVER (ORDER BY gp DESC, sku_id) / SUM(gp) OVER () AS cum_gp
  FROM sku
)
SELECT
  product_name,
  category,
  ROUND(revenue / 1e6, 1) AS revenue_mln,
  ROUND(gp / 1e6, 1) AS gp_mln,
  ROUND(gp / revenue * 100, 1) AS margin_pct,
  CASE WHEN cum_rev <= 0.80 THEN 'A' WHEN cum_rev <= 0.95 THEN 'B' ELSE 'C' END AS abc_revenue,
  CASE WHEN cum_gp <= 0.80 THEN 'A' WHEN cum_gp <= 0.95 THEN 'B' ELSE 'C' END AS abc_profit
FROM ranked
ORDER BY margin_pct;

-- ======================================================================
-- А74. Питання 18: структура маржі за категоріями
-- ======================================================================
SELECT
  p.category,
  ROUND(SUM(o.net_revenue_uah) / 1e6, 1) AS revenue_mln,
  ROUND((1 - SUM(o.net_revenue_uah) / SUM(o.gross_revenue_uah)) * 100, 1) AS discount_pct,
  ROUND(SUM(o.cogs_uah) / SUM(o.net_revenue_uah) * 100, 1) AS cogs_pct,
  ROUND(SUM(o.logistics_cost_uah) / SUM(o.net_revenue_uah) * 100, 1) AS logistics_pct,
  ROUND(SUM(o.gross_profit_uah) / SUM(o.net_revenue_uah) * 100, 1) AS margin_pct,
  ROUND(SUM(o.net_revenue_uah) / SUM(o.volume_liters), 1) AS revenue_per_liter
FROM `cchbc_project.orders_clean` AS o
JOIN `cchbc_project.products` AS p USING (sku_id)
WHERE EXTRACT(YEAR FROM o.order_date) = 2026
GROUP BY p.category
ORDER BY margin_pct;
