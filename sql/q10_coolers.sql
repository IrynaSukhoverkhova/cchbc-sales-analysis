-- Бізнес-питання 10. Чи окупаються холодильники?
-- Google BigQuery, датасет cchbc_project. Номери запитів відповідають додатку А звіту.

-- ======================================================================
-- А51. Питання 10: прибутковість холодильників за моделями
-- ======================================================================
SELECT
  c.model,
  COUNT(DISTINCT c.cooler_id) AS n_coolers,
  ROUND(AVG(p.cooler_sales_cases), 1) AS cases_per_month,
  ROUND(AVG(p.cooler_gross_profit_uah), 0) AS gp_per_month,
  ROUND(AVG(p.service_cost_uah), 0) AS service_per_month,
  ROUND(AVG(c.purchase_cost_uah / 84), 0) AS depreciation_per_month,
  ROUND(AVG(p.cooler_gross_profit_uah - p.service_cost_uah - c.purchase_cost_uah / 84), 0) AS net_profit_per_month,
  ROUND((AVG(c.purchase_cost_uah) + AVG(c.install_cost_uah))
        / (AVG(p.cooler_gross_profit_uah) - AVG(p.service_cost_uah)), 1) AS payback_months
FROM `cchbc_project.cooler_performance_monthly` AS p
JOIN `cchbc_project.coolers` AS c USING (cooler_id)
GROUP BY c.model
ORDER BY payback_months;

-- ======================================================================
-- А52. Питання 10: прибутковість і втрати за регіонами
-- ======================================================================
WITH perf AS (
  SELECT
    c.macro_region,
    COUNT(DISTINCT c.cooler_id) AS n_active,
    ROUND(AVG(p.cooler_sales_cases), 1) AS cases_per_month,
    ROUND(AVG(p.purity_pct), 1) AS purity_pct,
    ROUND(AVG(p.cooler_gross_profit_uah), 0) AS gp_per_month,
    ROUND(AVG(p.cooler_gross_profit_uah - p.service_cost_uah - c.purchase_cost_uah / 84), 0) AS net_profit_per_month,
    ROUND((AVG(c.purchase_cost_uah) + AVG(c.install_cost_uah))
          / (AVG(p.cooler_gross_profit_uah) - AVG(p.service_cost_uah)), 1) AS payback_months
  FROM `cchbc_project.cooler_performance_monthly` AS p
  JOIN `cchbc_project.coolers` AS c USING (cooler_id)
  GROUP BY c.macro_region
),
removed AS (
  SELECT
    macro_region,
    COUNT(*) AS n_total,
    COUNTIF(removal_date IS NOT NULL) AS n_removed,
    COUNTIF(removal_reason = 'Пошкоджено внаслідок обстрілу') AS n_shelled
  FROM `cchbc_project.coolers`
  GROUP BY macro_region
)
SELECT
  p.*,
  r.n_removed,
  ROUND(r.n_removed / r.n_total * 100, 1) AS removed_pct,
  r.n_shelled
FROM perf AS p
JOIN removed AS r USING (macro_region)
ORDER BY payback_months;

-- ======================================================================
-- А53. Питання 10: додатковий ефект холодильника (DiD)
-- ======================================================================
WITH first_cooler AS (
  SELECT customer_id, DATE_TRUNC(MIN(install_date), MONTH) AS install_month
  FROM `cchbc_project.coolers`
  WHERE placement = 'Прямий клієнт'
  GROUP BY customer_id
),
cust AS (
  SELECT
    customer_id,
    channel,
    DATE_TRUNC(contract_start, MONTH) AS start_m,
    DATE_TRUNC(contract_end, MONTH) AS end_m
  FROM `cchbc_project.customers`
  WHERE channel IN ('Традиційна роздріб', 'HoReCa')
),
treated AS (
  SELECT
    c.customer_id,
    c.channel,
    f.install_month,
    DATE_SUB(f.install_month, INTERVAL 6 MONTH) AS pre_start,
    DATE_SUB(f.install_month, INTERVAL 1 MONTH) AS pre_end,
    DATE_ADD(f.install_month, INTERVAL 1 MONTH) AS post_start,
    DATE_ADD(f.install_month, INTERVAL 6 MONTH) AS post_end
  FROM first_cooler AS f
  JOIN cust AS c USING (customer_id)
  WHERE f.install_month BETWEEN '2024-07-01' AND '2026-06-01'
    AND c.start_m <= DATE_SUB(f.install_month, INTERVAL 6 MONTH)
    AND (c.end_m IS NULL OR c.end_m >= DATE_ADD(f.install_month, INTERVAL 6 MONTH))
),
control AS (
  SELECT *
  FROM cust
  WHERE customer_id NOT IN (SELECT customer_id FROM first_cooler)
),
monthly AS (
  SELECT customer_id, DATE_TRUNC(order_date, MONTH) AS m, SUM(gross_profit_uah) AS gp
  FROM `cchbc_project.orders_clean`
  GROUP BY customer_id, m
),
t_side AS (
  SELECT
    t.customer_id,
    t.channel,
    SUM(IF(m.m BETWEEN t.pre_start AND t.pre_end, m.gp, 0)) / 6 AS t_pre,
    SUM(IF(m.m BETWEEN t.post_start AND t.post_end, m.gp, 0)) / 6 AS t_post
  FROM treated AS t
  LEFT JOIN monthly AS m USING (customer_id)
  GROUP BY t.customer_id, t.channel
),
c_pairs AS (
  SELECT
    t.customer_id,
    k.customer_id AS control_id,
    SUM(IF(m.m BETWEEN t.pre_start AND t.pre_end, m.gp, 0)) / 6 AS k_pre,
    SUM(IF(m.m BETWEEN t.post_start AND t.post_end, m.gp, 0)) / 6 AS k_post
  FROM treated AS t
  JOIN control AS k
    ON k.start_m <= t.pre_start
   AND (k.end_m IS NULL OR k.end_m >= t.post_end)
  LEFT JOIN monthly AS m ON m.customer_id = k.customer_id
  GROUP BY t.customer_id, control_id
),
c_side AS (
  SELECT customer_id, AVG(k_pre) AS c_pre, AVG(k_post) AS c_post
  FROM c_pairs
  GROUP BY customer_id
),
did_calc AS (
  SELECT
    t.*,
    c.c_pre,
    c.c_post,
    (t.t_post - t.t_pre) - (c.c_post - c.c_pre) AS did
  FROM t_side AS t
  JOIN c_side AS c USING (customer_id)
)
SELECT
  channel,
  COUNT(*) AS n_customers,
  ROUND(AVG(t_pre)) AS treated_pre,
  ROUND(AVG(t_post)) AS treated_post,
  ROUND(AVG(c_pre)) AS control_pre,
  ROUND(AVG(c_post)) AS control_post,
  ROUND(AVG(did)) AS did_gp_per_month,
  ROUND(AVG(did) / STDDEV_SAMP(did) * SQRT(COUNT(*)), 2) AS t_stat
FROM did_calc
GROUP BY ROLLUP(channel)
ORDER BY channel;

-- ======================================================================
-- А54. Питання 10: окупність на повному та додатковому прибутку
-- ======================================================================
WITH first_cooler AS (
  SELECT customer_id, DATE_TRUNC(MIN(install_date), MONTH) AS install_month
  FROM `cchbc_project.coolers`
  WHERE placement = 'Прямий клієнт'
  GROUP BY customer_id
),
cust AS (
  SELECT
    customer_id,
    channel,
    DATE_TRUNC(contract_start, MONTH) AS start_m,
    DATE_TRUNC(contract_end, MONTH) AS end_m
  FROM `cchbc_project.customers`
  WHERE channel IN ('Традиційна роздріб', 'HoReCa')
),
treated AS (
  SELECT
    c.customer_id,
    c.channel,
    f.install_month,
    DATE_SUB(f.install_month, INTERVAL 6 MONTH) AS pre_start,
    DATE_SUB(f.install_month, INTERVAL 1 MONTH) AS pre_end,
    DATE_ADD(f.install_month, INTERVAL 1 MONTH) AS post_start,
    DATE_ADD(f.install_month, INTERVAL 6 MONTH) AS post_end
  FROM first_cooler AS f
  JOIN cust AS c USING (customer_id)
  WHERE f.install_month BETWEEN '2024-07-01' AND '2026-06-01'
    AND c.start_m <= DATE_SUB(f.install_month, INTERVAL 6 MONTH)
    AND (c.end_m IS NULL OR c.end_m >= DATE_ADD(f.install_month, INTERVAL 6 MONTH))
),
control AS (
  SELECT *
  FROM cust
  WHERE customer_id NOT IN (SELECT customer_id FROM first_cooler)
),
monthly AS (
  SELECT customer_id, DATE_TRUNC(order_date, MONTH) AS m, SUM(gross_profit_uah) AS gp
  FROM `cchbc_project.orders_clean`
  GROUP BY customer_id, m
),
t_side AS (
  SELECT
    t.customer_id,
    t.channel,
    SUM(IF(m.m BETWEEN t.pre_start AND t.pre_end, m.gp, 0)) / 6 AS t_pre,
    SUM(IF(m.m BETWEEN t.post_start AND t.post_end, m.gp, 0)) / 6 AS t_post
  FROM treated AS t
  LEFT JOIN monthly AS m USING (customer_id)
  GROUP BY t.customer_id, t.channel
),
c_pairs AS (
  SELECT
    t.customer_id,
    k.customer_id AS control_id,
    SUM(IF(m.m BETWEEN t.pre_start AND t.pre_end, m.gp, 0)) / 6 AS k_pre,
    SUM(IF(m.m BETWEEN t.post_start AND t.post_end, m.gp, 0)) / 6 AS k_post
  FROM treated AS t
  JOIN control AS k
    ON k.start_m <= t.pre_start
   AND (k.end_m IS NULL OR k.end_m >= t.post_end)
  LEFT JOIN monthly AS m ON m.customer_id = k.customer_id
  GROUP BY t.customer_id, control_id
),
c_side AS (
  SELECT customer_id, AVG(k_pre) AS c_pre, AVG(k_post) AS c_post
  FROM c_pairs
  GROUP BY customer_id
),
did_calc AS (
  SELECT
    t.*,
    c.c_pre,
    c.c_post,
    (t.t_post - t.t_pre) - (c.c_post - c.c_pre) AS did
  FROM t_side AS t
  JOIN c_side AS c USING (customer_id)
),
new_coolers AS (
  SELECT
    t.customer_id,
    cl.cooler_id,
    cl.purchase_cost_uah + cl.install_cost_uah AS investment,
    FORMAT_DATE('%Y-%m', t.post_start) AS ps,
    FORMAT_DATE('%Y-%m', t.post_end) AS pe
  FROM treated AS t
  JOIN `cchbc_project.coolers` AS cl
    ON cl.customer_id = t.customer_id
   AND cl.placement = 'Прямий клієнт'
   AND DATE_TRUNC(cl.install_date, MONTH) = t.install_month
),
cooler_inv AS (
  SELECT customer_id, COUNT(*) AS n_coolers, SUM(investment) AS investment
  FROM new_coolers
  GROUP BY customer_id
),
cooler_perf AS (
  SELECT
    n.customer_id,
    SUM(p.cooler_gross_profit_uah) / 6 AS cooler_gp,
    SUM(p.service_cost_uah) / 6 AS service
  FROM new_coolers AS n
  LEFT JOIN `cchbc_project.cooler_performance_monthly` AS p
    ON p.cooler_id = n.cooler_id
   AND p.month BETWEEN n.ps AND n.pe
  GROUP BY n.customer_id
)
SELECT
  d.channel,
  SUM(i.n_coolers) AS n_coolers,
  ROUND(SUM(p.cooler_gp) / SUM(i.n_coolers)) AS cooler_gp_per_cooler,
  ROUND(SUM(d.did) / SUM(i.n_coolers)) AS incremental_gp_per_cooler,
  ROUND(SUM(d.did) / SUM(p.cooler_gp) * 100, 1) AS incremental_share_pct,
  ROUND(SUM(p.service) / SUM(i.n_coolers)) AS service_per_cooler,
  ROUND(SUM(i.investment) / SUM(i.n_coolers)) AS investment_per_cooler,
  ROUND(SUM(i.investment) / (SUM(p.cooler_gp) - SUM(p.service)), 1) AS payback_full_months,
  ROUND(SUM(i.investment) / (SUM(d.did) - SUM(p.service)), 1) AS payback_incremental_months
FROM did_calc AS d
JOIN cooler_inv AS i USING (customer_id)
JOIN cooler_perf AS p USING (customer_id)
GROUP BY ROLLUP(d.channel)
ORDER BY d.channel;
