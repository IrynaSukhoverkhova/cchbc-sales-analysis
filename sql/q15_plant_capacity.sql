-- Бізнес-питання 15. Чи вистачає потужності заводу?
-- Google BigQuery, датасет cchbc_project. Номери запитів відповідають додатку А звіту.

-- ======================================================================
-- А65. Питання 15: завантаження ліній (січень-серпень)
-- ======================================================================
SELECT
  line_group,
  EXTRACT(YEAR FROM week_start) AS year,
  SUM(actual_output_cases) AS output_cases,
  ROUND(SUM(actual_output_cases) / SUM(capacity_cases) * 100, 1) AS utilization_pct,
  ROUND(SUM(actual_output_cases) / SUM(planned_output_cases) * 100, 1) AS plan_fill_pct,
  ROUND(AVG(IF(EXTRACT(MONTH FROM week_start) BETWEEN 6 AND 8,
               actual_output_cases / capacity_cases * 100, NULL)), 1) AS summer_avg_util_pct,
  ROUND(MAX(IF(EXTRACT(MONTH FROM week_start) BETWEEN 6 AND 8,
               actual_output_cases / capacity_cases * 100, NULL)), 1) AS summer_max_util_pct,
  COUNTIF(actual_output_cases > capacity_cases) AS weeks_over_capacity
FROM `cchbc_project.plant_output_weekly`
WHERE EXTRACT(MONTH FROM week_start) <= 8
  AND week_start < '2026-08-31'
GROUP BY line_group, year
ORDER BY line_group, year;

-- ======================================================================
-- А66. Питання 15: простої та втрачена потужність
-- ======================================================================
SELECT
  CASE
    WHEN week_start >= '2026-11-02' THEN '4) відновлення'
    WHEN week_start >= '2026-08-31' THEN '3) атака'
    WHEN week_start BETWEEN '2025-09-01' AND '2025-09-21' THEN '2) збій 2025'
    ELSE '1) звичайний'
  END AS period,
  downtime_reason,
  COUNT(*) AS line_weeks,
  ROUND(SUM(downtime_hours), 1) AS downtime_hours,
  ROUND(AVG(downtime_hours), 1) AS avg_hours_per_line_week,
  ROUND(SUM(downtime_hours / 168 * capacity_cases)) AS capacity_lost_cases
FROM `cchbc_project.plant_output_weekly`
GROUP BY period, downtime_reason
ORDER BY period, capacity_lost_cases DESC;

-- ======================================================================
-- А67. Питання 15: завантаження та простої за сезонами
-- ======================================================================
SELECT
  CASE
    WHEN EXTRACT(MONTH FROM week_start) IN (11, 12, 1, 2) THEN 'зима'
    WHEN EXTRACT(MONTH FROM week_start) BETWEEN 6 AND 8 THEN 'літо'
    ELSE 'інші місяці'
  END AS season,
  ROUND(AVG(actual_output_cases / capacity_cases * 100), 1) AS avg_utilization_pct,
  ROUND(AVG(downtime_hours), 1) AS avg_downtime_hours
FROM `cchbc_project.plant_output_weekly`
WHERE week_start < '2026-08-31'
GROUP BY season
ORDER BY avg_utilization_pct;

-- ======================================================================
-- А68. Питання 15: попит на банки влітку проти потужності CAN
-- ======================================================================
WITH can_summer AS (
  SELECT
    EXTRACT(YEAR FROM o.order_date) AS year,
    SUM(o.cases_ordered) AS demand_cases
  FROM `cchbc_project.orders_clean` AS o
  JOIN `cchbc_project.products` AS p USING (sku_id)
  WHERE p.pack_type = 'CAN'
    AND EXTRACT(MONTH FROM o.order_date) BETWEEN 6 AND 8
  GROUP BY year
),
capacity AS (
  SELECT 13 * MAX(capacity_cases) AS summer_capacity
  FROM `cchbc_project.plant_output_weekly`
  WHERE line_group = 'CAN'
),
history AS (
  SELECT
    CAST(year AS STRING) AS scenario,
    demand_cases,
    ROUND((demand_cases / LAG(demand_cases) OVER (ORDER BY year) - 1) * 100, 1) AS growth_pct
  FROM can_summer
),
forecast AS (
  SELECT '2027: +10%' AS scenario, ROUND(demand_cases * 1.10) AS demand_cases, 10.0 AS growth_pct
  FROM can_summer WHERE year = 2026
  UNION ALL
  SELECT '2027: +21%', ROUND(demand_cases * 1.21), 21.0
  FROM can_summer WHERE year = 2026
)
SELECT
  s.scenario,
  s.demand_cases,
  s.growth_pct,
  c.summer_capacity,
  ROUND(s.demand_cases / c.summer_capacity * 100, 1) AS demand_vs_capacity_pct,
  GREATEST(s.demand_cases - c.summer_capacity, 0) AS shortage_cases
FROM (SELECT * FROM history UNION ALL SELECT * FROM forecast) AS s
CROSS JOIN capacity AS c
ORDER BY s.scenario;
