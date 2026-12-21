-- Бізнес-питання 1. Як змінювалися виручка й валовий прибуток по місяцях? Чи є сезонність?
-- Google BigQuery, датасет cchbc_project. Номери запитів відповідають додатку А звіту.

-- ======================================================================
-- А10. Виручка, прибуток і маржа по місяцях
-- ======================================================================
SELECT
  DATE_TRUNC(order_date, MONTH) AS month,
  ROUND(SUM(net_revenue_uah) / 1e6, 1) AS net_revenue_mln,
  ROUND(SUM(gross_profit_uah) / 1e6, 1) AS gross_profit_mln,
  ROUND(SUM(gross_profit_uah) / SUM(net_revenue_uah) * 100, 1) AS gross_margin_pct
FROM `cchbc_project.orders_clean`
GROUP BY month
ORDER BY month;

-- ======================================================================
-- А11. Підсумки за роками
-- ======================================================================
SELECT
  EXTRACT(YEAR FROM order_date) AS year,
  ROUND(SUM(net_revenue_uah) / 1e6, 1) AS net_revenue_mln,
  ROUND(SUM(volume_liters) / 1e6, 1) AS volume_mln_liters,
  ROUND(SUM(gross_profit_uah) / 1e6, 1) AS gross_profit_mln,
  ROUND(SUM(gross_profit_uah) / SUM(net_revenue_uah) * 100, 1) AS gross_margin_pct
FROM `cchbc_project.orders_clean`
GROUP BY year
ORDER BY year;

-- ======================================================================
-- А12. Зростання рік до року, повні роки (LAG)
-- ======================================================================
WITH yearly AS (
  SELECT
    EXTRACT(YEAR FROM order_date) AS year,
    SUM(net_revenue_uah) AS net_revenue,
    SUM(volume_liters) AS volume
  FROM `cchbc_project.orders_clean`
  GROUP BY year
)

SELECT
  year,
  ROUND(net_revenue / 1e6, 1) AS net_revenue_mln,
  ROUND((net_revenue / LAG(net_revenue) OVER (ORDER BY year) - 1) * 100, 1) AS revenue_growth_pct,
  ROUND(volume / 1e6, 1) AS volume_mln_liters,
  ROUND((volume / LAG(volume) OVER (ORDER BY year) - 1) * 100, 1) AS volume_growth_pct
FROM yearly
ORDER BY year;

-- ======================================================================
-- А13. Зростання рік до року за періодами року
-- ======================================================================
-- січень–серпень: BETWEEN 1 AND 8; атака: BETWEEN 9 AND 10; відновлення: BETWEEN 11 AND 12
WITH yearly AS (
  SELECT
    EXTRACT(YEAR FROM order_date) AS year,
    SUM(net_revenue_uah) AS net_revenue,
    SUM(volume_liters) AS volume
  FROM `cchbc_project.orders_clean`
  WHERE EXTRACT(MONTH FROM order_date) BETWEEN 1 AND 8
  GROUP BY year
)

SELECT
  year,
  ROUND((net_revenue / LAG(net_revenue) OVER (ORDER BY year) - 1) * 100, 1) AS revenue_growth_pct,
  ROUND((volume / LAG(volume) OVER (ORDER BY year) - 1) * 100, 1) AS volume_growth_pct
FROM yearly
ORDER BY year;

-- ======================================================================
-- А14. Гіпотеза, крок 1: маржа й зважена знижка по місяцях 2024 року
-- ======================================================================
SELECT
  DATE_TRUNC(order_date, MONTH) AS month,
  ROUND(SUM(gross_profit_uah) / SUM(net_revenue_uah) * 100, 1) AS gross_margin_pct,
  ROUND((1 - SUM(net_revenue_uah) / SUM(gross_revenue_uah)) * 100, 1) AS discount_pct
FROM `cchbc_project.orders_clean`
WHERE EXTRACT(YEAR FROM order_date) = 2024
GROUP BY month
ORDER BY month;

-- ======================================================================
-- А15. Гіпотеза, крок 2: продажі з промо й без промо, червень–липень 2024
-- ======================================================================
SELECT
  DATE_TRUNC(order_date, MONTH) AS month,
  promo_flag,
  ROUND(SUM(gross_profit_uah) / SUM(net_revenue_uah) * 100, 1) AS gross_margin_pct,
  ROUND((1 - SUM(net_revenue_uah) / SUM(gross_revenue_uah)) * 100, 1) AS discount_pct,
  ROUND(SUM(net_revenue_uah) / 1e6, 1) AS net_revenue_mln
FROM `cchbc_project.orders_clean`
WHERE order_date BETWEEN '2024-06-01' AND '2024-07-31'
GROUP BY month, promo_flag
ORDER BY month, promo_flag;

-- ======================================================================
-- А16. Гіпотеза, крок 3: маржа й знижка кожної акції (JOIN з promos)
-- ======================================================================
SELECT
  p.promo_name,
  p.brand,
  p.start_date,
  ROUND(SUM(o.gross_profit_uah) / SUM(o.net_revenue_uah) * 100, 1) AS gross_margin_pct,
  ROUND((1 - SUM(o.net_revenue_uah) / SUM(o.gross_revenue_uah)) * 100, 1) AS discount_pct,
  ROUND(SUM(o.net_revenue_uah) / 1e6, 1) AS net_revenue_mln
FROM `cchbc_project.orders_clean` AS o
JOIN `cchbc_project.promos` AS p USING (promo_id)
GROUP BY p.promo_name, p.brand, p.start_date
ORDER BY p.start_date;

-- ======================================================================
-- А17. Гіпотеза, крок 3: акція порівняно з тим самим брендом без акції
-- ======================================================================
WITH
promo_sales AS (
  SELECT
    p.promo_name,
    p.brand,
    p.start_date,
    EXTRACT(YEAR FROM o.order_date) AS year,
    SUM(o.gross_profit_uah) / SUM(o.net_revenue_uah) * 100 AS promo_margin,
    (1 - SUM(o.net_revenue_uah) / SUM(o.gross_revenue_uah)) * 100 AS promo_discount
  FROM `cchbc_project.orders_clean` AS o
  JOIN `cchbc_project.promos` AS p USING (promo_id)
  GROUP BY p.promo_name, p.brand, p.start_date, year
),

brand_base AS (
  SELECT
    pr.brand,
    EXTRACT(YEAR FROM o.order_date) AS year,
    SUM(o.gross_profit_uah) / SUM(o.net_revenue_uah) * 100 AS base_margin,
    (1 - SUM(o.net_revenue_uah) / SUM(o.gross_revenue_uah)) * 100 AS base_discount
  FROM `cchbc_project.orders_clean` AS o
  JOIN `cchbc_project.products` AS pr USING (sku_id)
  WHERE o.promo_flag = 0
  GROUP BY pr.brand, year
)

SELECT
  s.promo_name,
  s.brand,
  s.start_date,
  ROUND(b.base_margin, 1)                      AS margin_without_promo,
  ROUND(s.promo_margin, 1)                     AS margin_with_promo,
  ROUND(s.promo_margin - b.base_margin, 1)     AS margin_change_pp,
  ROUND(s.promo_discount - b.base_discount, 1) AS extra_discount_pp
FROM promo_sales AS s
JOIN brand_base AS b USING (brand, year)
ORDER BY margin_change_pp;

-- ======================================================================
-- А18. Окупність акції «Літо з Coca-Cola» 2024: продажі до й під час акції
-- ======================================================================
SELECT
  CASE WHEN o.order_date >= '2024-06-01' THEN '2_акція' ELSE '1_до акції' END AS period,
  CASE WHEN pr.brand = 'Coca-Cola' THEN 'Coca-Cola' ELSE 'інші бренди' END AS grp,
  SUM(o.cases_delivered) AS cases,
  ROUND(SUM(o.gross_profit_uah) / 1e6, 1) AS gross_profit_mln,
  ROUND(SUM(o.gross_profit_uah) / SUM(o.cases_delivered), 1) AS profit_per_case
FROM `cchbc_project.orders_clean` AS o
JOIN `cchbc_project.products` AS pr USING (sku_id)
WHERE o.order_date BETWEEN '2024-04-01' AND '2024-07-31'
GROUP BY period, grp
ORDER BY grp, period;

-- ======================================================================
-- А19. Окупність усіх акцій (різниця різниць)
-- ======================================================================
WITH
windows AS (
  SELECT
    promo_id, promo_name, brand, start_date, end_date,
    DATE_SUB(start_date, INTERVAL DATE_DIFF(end_date, start_date, DAY) + 1 DAY) AS pre_start,
    DATE_SUB(start_date, INTERVAL 1 DAY) AS pre_end
  FROM `cchbc_project.promos`
),

sales AS (
  SELECT o.order_date, o.cases_delivered, o.gross_profit_uah, pr.brand
  FROM `cchbc_project.orders_clean` AS o
  JOIN `cchbc_project.products` AS pr USING (sku_id)
),

excluded AS (
  SELECT w.promo_id, p2.brand
  FROM windows AS w
  JOIN `cchbc_project.promos` AS p2
    ON p2.brand != w.brand
   AND p2.start_date <= w.end_date
   AND p2.end_date >= w.pre_start
),

totals AS (
  SELECT
    w.promo_name, w.brand, w.start_date,
    SUM(IF(s.brand = w.brand  AND s.order_date >= w.start_date, s.cases_delivered, 0))  AS brand_cases_promo,
    SUM(IF(s.brand = w.brand  AND s.order_date <  w.start_date, s.cases_delivered, 0))  AS brand_cases_before,
    SUM(IF(s.brand = w.brand  AND s.order_date >= w.start_date, s.gross_profit_uah, 0)) AS brand_gp_promo,
    SUM(IF(s.brand = w.brand  AND s.order_date <  w.start_date, s.gross_profit_uah, 0)) AS brand_gp_before,
    SUM(IF(s.brand != w.brand AND s.order_date >= w.start_date, s.cases_delivered, 0))  AS control_cases_promo,
    SUM(IF(s.brand != w.brand AND s.order_date <  w.start_date, s.cases_delivered, 0))  AS control_cases_before
  FROM windows AS w
  JOIN sales AS s
    ON s.order_date BETWEEN w.pre_start AND w.end_date
  LEFT JOIN excluded AS e
    ON e.promo_id = w.promo_id AND e.brand = s.brand
  WHERE e.brand IS NULL
  GROUP BY w.promo_name, w.brand, w.start_date
)

SELECT
  promo_name,
  brand,
  start_date,
  ROUND((brand_cases_promo / brand_cases_before - 1) * 100, 1)     AS brand_growth_pct,
  ROUND((control_cases_promo / control_cases_before - 1) * 100, 1) AS season_growth_pct,
  ROUND((brand_cases_promo / (brand_cases_before * control_cases_promo / control_cases_before) - 1) * 100, 1) AS uplift_pct,
  ROUND(brand_gp_promo / 1e6, 1)                                               AS gp_actual_mln,
  ROUND(brand_gp_before * control_cases_promo / control_cases_before / 1e6, 1) AS gp_without_promo_mln,
  ROUND((brand_gp_promo - brand_gp_before * control_cases_promo / control_cases_before) / 1e6, 1) AS promo_result_mln
FROM totals
WHERE brand_cases_before > 0
ORDER BY start_date;

-- ======================================================================
-- А79. Частка бренду до, під час і після промоакції
-- ======================================================================
WITH windows AS (
  SELECT
    p.promo_id, p.promo_name, p.brand, w.period, w.d_from, w.d_to
  FROM `cchbc_project.promos` AS p,
  UNNEST([
    STRUCT('1 до' AS period, DATE_SUB(p.start_date, INTERVAL 30 DAY) AS d_from, DATE_SUB(p.start_date, INTERVAL 1 DAY) AS d_to),
    STRUCT('2 під час', p.start_date, p.end_date),
    STRUCT('3 після', DATE_ADD(p.end_date, INTERVAL 1 DAY), DATE_ADD(p.end_date, INTERVAL 30 DAY))
  ]) AS w
),
volumes AS (
  SELECT
    w.promo_id, w.promo_name, w.period,
    SUM(IF(pr.brand = w.brand, o.volume_liters, 0)) AS brand_liters,
    SUM(o.volume_liters) AS total_liters
  FROM windows AS w
  JOIN `cchbc_project.orders_clean` AS o
    ON o.order_date BETWEEN w.d_from AND w.d_to
  JOIN `cchbc_project.products` AS pr
    ON pr.sku_id = o.sku_id
  GROUP BY w.promo_id, w.promo_name, w.period
),
shares AS (
  SELECT promo_id, promo_name, period, brand_liters / total_liters * 100 AS share_pct
  FROM volumes
)
SELECT
  promo_id,
  promo_name,
  ROUND(MAX(IF(period = '1 до', share_pct, NULL)), 2) AS share_before,
  ROUND(MAX(IF(period = '2 під час', share_pct, NULL)), 2) AS share_during,
  ROUND(MAX(IF(period = '3 після', share_pct, NULL)), 2) AS share_after,
  ROUND(SAFE_DIVIDE(MAX(IF(period = '2 під час', share_pct, NULL)),
                    MAX(IF(period = '1 до', share_pct, NULL))) * 100 - 100, 1) AS during_vs_before_pct,
  ROUND(SAFE_DIVIDE(MAX(IF(period = '3 після', share_pct, NULL)),
                    MAX(IF(period = '1 до', share_pct, NULL))) * 100 - 100, 1) AS after_vs_before_pct
FROM shares
GROUP BY promo_id, promo_name
ORDER BY promo_id;
