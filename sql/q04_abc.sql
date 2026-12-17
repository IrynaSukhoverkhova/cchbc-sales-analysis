-- Бізнес-питання 4. Які SKU дають 80% виручки? (ABC-аналіз)
-- Google BigQuery, датасет cchbc_project. Номери запитів відповідають додатку А звіту.

-- ======================================================================
-- А25. Питання 4: ABC-аналіз SKU за 2026 рік
-- ======================================================================
WITH sku_revenue AS (
  SELECT
    o.sku_id,
    pr.product_name,
    SUM(o.net_revenue_uah) AS revenue
  FROM `cchbc_project.orders_clean` AS o
  JOIN `cchbc_project.products` AS pr USING (sku_id)
  WHERE EXTRACT(YEAR FROM o.order_date) = 2026
  GROUP BY o.sku_id, pr.product_name
),

ranked AS (
  SELECT
    sku_id,
    product_name,
    revenue,
    revenue / SUM(revenue) OVER () AS share,
    SUM(revenue) OVER (ORDER BY revenue DESC) / SUM(revenue) OVER () AS cum_share
  FROM sku_revenue
)

SELECT
  sku_id,
  product_name,
  ROUND(revenue / 1e6, 1)   AS revenue_mln,
  ROUND(share * 100, 1)     AS share_pct,
  ROUND(cum_share * 100, 1) AS cum_share_pct,
  CASE
    WHEN cum_share <= 0.80 THEN 'A'
    WHEN cum_share <= 0.95 THEN 'B'
    ELSE 'C'
  END AS abc_class
FROM ranked
ORDER BY revenue DESC;
