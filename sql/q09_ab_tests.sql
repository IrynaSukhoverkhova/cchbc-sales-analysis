-- Бізнес-питання 9. Чи працюють нові механіки продажів? (A/B-тести)
-- Google BigQuery, датасет cchbc_project. Номери запитів відповідають додатку А звіту.

-- ======================================================================
-- А42. Питання 9, тест 1: огляд груп
-- ======================================================================
SELECT
  `group`,
  COUNT(*) AS n_outlets,
  ROUND(AVG(cases_pre_4w), 2) AS avg_cases_pre,
  ROUND(AVG(cases_test_4w), 2) AS avg_cases_test,
  ROUND(AVG(cases_test_4w - cases_pre_4w), 2) AS avg_delta,
  ROUND(AVG(reordered_within_14d) * 100, 1) AS reorder_pct,
  ROUND(AVG(promo_cost_uah), 1) AS avg_promo_cost
FROM `cchbc_project.ab_test_promo_10plus1`
GROUP BY `group`
ORDER BY `group`;

-- ======================================================================
-- А43. Питання 9, тест 1: склад груп за типами точок
-- ======================================================================
SELECT
  outlet_type,
  COUNTIF(`group` = 'control') AS control_n,
  COUNTIF(`group` = 'treatment') AS treatment_n,
  ROUND(COUNTIF(`group` = 'control') / SUM(COUNTIF(`group` = 'control')) OVER () * 100, 1) AS control_pct,
  ROUND(COUNTIF(`group` = 'treatment') / SUM(COUNTIF(`group` = 'treatment')) OVER () * 100, 1) AS treatment_pct
FROM `cchbc_project.ab_test_promo_10plus1`
GROUP BY outlet_type
ORDER BY control_n DESC;

-- ======================================================================
-- А44. Питання 9, тест 1: t-тест Велча для обсягу
-- ======================================================================
WITH long AS (
  SELECT `group` AS grp, 'pre' AS metric, cases_pre_4w AS x FROM `cchbc_project.ab_test_promo_10plus1`
  UNION ALL
  SELECT `group`, 'test', cases_test_4w FROM `cchbc_project.ab_test_promo_10plus1`
  UNION ALL
  SELECT `group`, 'delta', cases_test_4w - cases_pre_4w FROM `cchbc_project.ab_test_promo_10plus1`
),
stats AS (
  SELECT metric, grp, COUNT(*) AS n, AVG(x) AS mean, VAR_SAMP(x) AS var
  FROM long
  GROUP BY metric, grp
),
ttest AS (
  SELECT
    t.metric,
    t.mean - c.mean AS diff,
    (t.mean - c.mean) / SQRT(t.var / t.n + c.var / c.n) AS t_stat
  FROM stats AS t
  JOIN stats AS c USING (metric)
  WHERE t.grp = 'treatment' AND c.grp = 'control'
),
with_k AS (
  SELECT *, 1 / (1 + 0.2316419 * ABS(t_stat)) AS k
  FROM ttest
)
SELECT
  metric,
  ROUND(diff, 3) AS diff_cases,
  ROUND(t_stat, 2) AS t_stat,
  2 * EXP(-t_stat * t_stat / 2) / SQRT(2 * ACOS(-1))
    * (0.319381530 * k - 0.356563782 * POW(k, 2) + 1.781477937 * POW(k, 3)
       - 1.821255978 * POW(k, 4) + 1.330274429 * POW(k, 5)) AS p_value
FROM with_k
ORDER BY metric;

-- ======================================================================
-- А45. Питання 9, тест 1: ефект за типами точок
-- ======================================================================
WITH by_type AS (
  SELECT
    outlet_type,
    AVG(IF(`group` = 'treatment', cases_test_4w - cases_pre_4w, NULL)) AS delta_treatment,
    AVG(IF(`group` = 'control', cases_test_4w - cases_pre_4w, NULL)) AS delta_control,
    COUNTIF(`group` = 'control') AS control_n
  FROM `cchbc_project.ab_test_promo_10plus1`
  GROUP BY outlet_type
)
SELECT
  outlet_type,
  ROUND(delta_treatment, 2) AS delta_treatment,
  ROUND(delta_control, 2) AS delta_control,
  ROUND(delta_treatment - delta_control, 2) AS uplift,
  ROUND(SUM((delta_treatment - delta_control) * control_n) OVER ()
        / SUM(control_n) OVER (), 3) AS uplift_balanced
FROM by_type
ORDER BY uplift DESC;

-- ======================================================================
-- А46. Питання 9, тест 1: z-тест для повторних замовлень
-- ======================================================================
WITH stats AS (
  SELECT
    COUNTIF(`group` = 'treatment') AS n_t,
    COUNTIF(`group` = 'control') AS n_c,
    AVG(IF(`group` = 'treatment', reordered_within_14d, NULL)) AS p_t,
    AVG(IF(`group` = 'control', reordered_within_14d, NULL)) AS p_c,
    AVG(reordered_within_14d) AS p_pool
  FROM `cchbc_project.ab_test_promo_10plus1`
),
ztest AS (
  SELECT
    *,
    (p_t - p_c) / SQRT(p_pool * (1 - p_pool) * (1 / n_t + 1 / n_c)) AS z
  FROM stats
),
with_k AS (
  SELECT *, 1 / (1 + 0.2316419 * ABS(z)) AS k
  FROM ztest
)
SELECT
  ROUND(p_t * 100, 1) AS reorder_treatment_pct,
  ROUND(p_c * 100, 1) AS reorder_control_pct,
  ROUND((p_t - p_c) * 100, 1) AS diff_pp,
  ROUND(z, 2) AS z_stat,
  2 * EXP(-z * z / 2) / SQRT(2 * ACOS(-1))
    * (0.319381530 * k - 0.356563782 * POW(k, 2) + 1.781477937 * POW(k, 3)
       - 1.821255978 * POW(k, 4) + 1.330274429 * POW(k, 5)) AS p_value
FROM with_k;

-- ======================================================================
-- А47. Питання 9, тест 1: окупність акції за типами точок
-- ======================================================================
WITH gp AS (
  SELECT SUM(gross_profit_uah) / SUM(cases_delivered) AS gp_per_case
  FROM `cchbc_project.orders_clean`
  WHERE channel = 'Традиційна роздріб'
    AND order_date BETWEEN '2026-01-01' AND '2026-08-31'
),
by_type AS (
  SELECT
    outlet_type,
    AVG(IF(`group` = 'treatment', cases_test_4w - cases_pre_4w, NULL))
      - AVG(IF(`group` = 'control', cases_test_4w - cases_pre_4w, NULL)) AS uplift_cases,
    AVG(IF(`group` = 'treatment', promo_cost_uah, NULL)) AS cost_per_outlet
  FROM `cchbc_project.ab_test_promo_10plus1`
  GROUP BY outlet_type
)
SELECT
  b.outlet_type,
  ROUND(g.gp_per_case, 1) AS gp_per_case,
  ROUND(b.uplift_cases, 2) AS uplift_cases,
  ROUND(b.uplift_cases * g.gp_per_case, 1) AS extra_gp_per_outlet,
  ROUND(b.cost_per_outlet, 1) AS cost_per_outlet,
  ROUND((b.uplift_cases * g.gp_per_case - b.cost_per_outlet) / b.cost_per_outlet * 100, 1) AS roi_pct,
  ROUND(b.cost_per_outlet / g.gp_per_case, 1) AS breakeven_cases
FROM by_type AS b
CROSS JOIN gp AS g
ORDER BY roi_pct DESC;

-- ======================================================================
-- А48. Питання 9, тест 2: огляд груп і сегментів
-- ======================================================================
SELECT
  `group`,
  segment,
  COUNT(*) AS n_outlets,
  ROUND(AVG(pre_period_orders_60d), 2) AS avg_orders_pre,
  ROUND(AVG(test_period_orders_60d), 2) AS avg_orders_test,
  ROUND(AVG(avg_order_value_uah), 0) AS avg_order_value,
  ROUND(AVG(volume_liters_60d), 0) AS avg_volume_l,
  ROUND(AVG(reordered_within_30d) * 100, 1) AS reorder_pct,
  ROUND(AVG(app_active_days), 1) AS avg_app_days
FROM `cchbc_project.ab_test_b2b_app`
GROUP BY ROLLUP(`group`, segment)
ORDER BY `group`, segment;

-- ======================================================================
-- А49. Питання 9, тест 2: t-тести Велча для метрик
-- ======================================================================
WITH long AS (
  SELECT `group` AS grp, '1_orders_pre' AS metric, CAST(pre_period_orders_60d AS FLOAT64) AS x FROM `cchbc_project.ab_test_b2b_app`
  UNION ALL
  SELECT `group`, '2_orders_test', test_period_orders_60d FROM `cchbc_project.ab_test_b2b_app`
  UNION ALL
  SELECT `group`, '3_orders_delta', test_period_orders_60d - pre_period_orders_60d FROM `cchbc_project.ab_test_b2b_app`
  UNION ALL
  SELECT `group`, '4_order_value', avg_order_value_uah FROM `cchbc_project.ab_test_b2b_app`
  UNION ALL
  SELECT `group`, '5_volume_l', volume_liters_60d FROM `cchbc_project.ab_test_b2b_app`
),
stats AS (
  SELECT metric, grp, COUNT(*) AS n, AVG(x) AS mean, VAR_SAMP(x) AS var
  FROM long
  GROUP BY metric, grp
),
ttest AS (
  SELECT
    t.metric,
    t.mean - c.mean AS diff,
    (t.mean - c.mean) / SQRT(t.var / t.n + c.var / c.n) AS t_stat
  FROM stats AS t
  JOIN stats AS c USING (metric)
  WHERE t.grp = 'Treatment' AND c.grp = 'Control'
),
with_k AS (
  SELECT *, 1 / (1 + 0.2316419 * ABS(t_stat)) AS k
  FROM ttest
)
SELECT
  metric,
  ROUND(diff, 3) AS diff,
  ROUND(t_stat, 2) AS t_stat,
  2 * EXP(-t_stat * t_stat / 2) / SQRT(2 * ACOS(-1))
    * (0.319381530 * k - 0.356563782 * POW(k, 2) + 1.781477937 * POW(k, 3)
       - 1.821255978 * POW(k, 4) + 1.330274429 * POW(k, 5)) AS p_value
FROM with_k
ORDER BY metric;

-- ======================================================================
-- А50. Питання 9, тест 2: z-тест для повторних замовлень
-- ======================================================================
WITH stats AS (
  SELECT
    COUNTIF(`group` = 'Treatment') AS n_t,
    COUNTIF(`group` = 'Control') AS n_c,
    AVG(IF(`group` = 'Treatment', reordered_within_30d, NULL)) AS p_t,
    AVG(IF(`group` = 'Control', reordered_within_30d, NULL)) AS p_c,
    AVG(reordered_within_30d) AS p_pool
  FROM `cchbc_project.ab_test_b2b_app`
),
ztest AS (
  SELECT
    *,
    (p_t - p_c) / SQRT(p_pool * (1 - p_pool) * (1 / n_t + 1 / n_c)) AS z
  FROM stats
),
with_k AS (
  SELECT *, 1 / (1 + 0.2316419 * ABS(z)) AS k
  FROM ztest
)
SELECT
  ROUND(p_t * 100, 1) AS reorder_treatment_pct,
  ROUND(p_c * 100, 1) AS reorder_control_pct,
  ROUND((p_t - p_c) * 100, 1) AS diff_pp,
  ROUND(z, 2) AS z_stat,
  2 * EXP(-z * z / 2) / SQRT(2 * ACOS(-1))
    * (0.319381530 * k - 0.356563782 * POW(k, 2) + 1.781477937 * POW(k, 3)
       - 1.821255978 * POW(k, 4) + 1.330274429 * POW(k, 5)) AS p_value
FROM with_k;
