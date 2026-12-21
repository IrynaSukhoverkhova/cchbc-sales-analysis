-- Бізнес-питання 12. Як ціна впливає на обсяг продажів? (еластичність)
-- Google BigQuery, датасет cchbc_project. Номери запитів відповідають додатку А звіту.

-- ======================================================================
-- А59. Питання 12: ефект знижки на обсяг (fixed effects)
-- ======================================================================
WITH lines AS (
  SELECT
    customer_id,
    sku_id,
    FORMAT_DATE('%Y-%m', order_date) AS month,
    discount_pct AS d,
    LN(cases_ordered) AS lq
  FROM `cchbc_project.orders_clean`
  WHERE order_date NOT BETWEEN '2026-09-01' AND '2026-10-31'
    AND cases_ordered > 0
),
demeaned AS (
  SELECT
    d,
    lq,
    d - AVG(d) OVER (PARTITION BY customer_id, sku_id) AS d_cs,
    lq - AVG(lq) OVER (PARTITION BY customer_id, sku_id) AS lq_cs,
    d - AVG(d) OVER (PARTITION BY customer_id, sku_id, month) AS d_csm,
    lq - AVG(lq) OVER (PARTITION BY customer_id, sku_id, month) AS lq_csm
  FROM lines
)
SELECT
  COUNT(*) AS n_lines,
  ROUND(COVAR_POP(d, lq) / VAR_POP(d), 2) AS slope_naive,
  ROUND(SUM(d_cs * lq_cs) / SUM(d_cs * d_cs), 2) AS slope_customer_sku,
  ROUND(SUM(d_csm * lq_csm) / SUM(d_csm * d_csm), 2) AS slope_customer_sku_month
FROM demeaned;

-- ======================================================================
-- А60. Питання 12: підвищення прайсу та обсяг (SKU з 2024 року, січень–серпень)
-- ======================================================================
WITH old_skus AS (
  SELECT UPPER(TRIM(sku_id)) AS sku_id
  FROM `cchbc_project.products`
  WHERE launch_date < '2024-01-01'
),
base AS (
  SELECT
    EXTRACT(YEAR FROM o.order_date) AS year,
    o.sku_id,
    o.list_price_case_uah,
    o.cases_ordered,
    o.gross_revenue_uah,
    o.net_revenue_uah
  FROM `cchbc_project.orders_clean` AS o
  JOIN old_skus USING (sku_id)
  WHERE EXTRACT(MONTH FROM o.order_date) <= 8
),
price_by_sku AS (
  SELECT sku_id, year, AVG(list_price_case_uah) AS list_price
  FROM base
  GROUP BY sku_id, year
),
price_changes AS (
  SELECT
    sku_id,
    year,
    list_price / LAG(list_price) OVER (PARTITION BY sku_id ORDER BY year) - 1 AS change
  FROM price_by_sku
),
price_index AS (
  SELECT
    year,
    AVG(change) * 100 AS list_price_change_pct
  FROM price_changes
  GROUP BY year
)
SELECT
  b.year,
  COUNT(DISTINCT b.sku_id) AS n_skus,
  SUM(b.cases_ordered) AS cases_ordered,
  ROUND((SUM(b.cases_ordered) / LAG(SUM(b.cases_ordered)) OVER (ORDER BY b.year) - 1) * 100, 2) AS volume_change_pct,
  ROUND(ANY_VALUE(p.list_price_change_pct), 2) AS list_price_change_pct,
  ROUND((1 - SUM(b.net_revenue_uah) / SUM(b.gross_revenue_uah)) * 100, 2) AS avg_discount_pct
FROM base AS b
JOIN price_index AS p USING (year)
GROUP BY b.year
ORDER BY b.year;

-- ======================================================================
-- А80. Реакція обсягу на знижку за каналами (фіксовані ефекти)
-- ======================================================================
WITH base AS (
  SELECT
    channel,
    customer_id,
    sku_id,
    FORMAT_DATE('%Y-%m', order_date) AS ym,
    discount_pct,
    LN(cases_ordered) AS lq
  FROM `cchbc_project.orders_clean`
  WHERE cases_ordered > 0
    AND order_date NOT BETWEEN '2026-09-01' AND '2026-10-31'
),
demeaned AS (
  SELECT
    channel,
    discount_pct,
    discount_pct - AVG(discount_pct) OVER (PARTITION BY customer_id, sku_id, ym) AS d,
    lq - AVG(lq) OVER (PARTITION BY customer_id, sku_id, ym) AS q
  FROM base
)
SELECT
  channel,
  COUNT(*) AS lines,
  ROUND(AVG(discount_pct) * 100, 1) AS avg_discount_pct,
  ROUND(SUM(d * q) / SUM(d * d), 1) AS volume_effect_per_1pp_pct
FROM demeaned
GROUP BY channel
ORDER BY avg_discount_pct DESC;
