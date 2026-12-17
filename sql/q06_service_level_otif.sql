-- Бізнес-питання 6. Який рівень сервісу на кожному складі? (fill rate і OTIF)
-- Google BigQuery, датасет cchbc_project. Номери запитів відповідають додатку А звіту.

-- ======================================================================
-- А31. Питання 6: fill rate і OTIF за складами та періодами
-- ======================================================================
WITH lines AS (
  SELECT
    *,
    CASE
      WHEN order_date >= '2026-11-01' THEN '3_відновлення'
      WHEN order_date >= '2026-09-01' THEN '2_атака'
      ELSE '1_звичайний'
    END AS period
  FROM `cchbc_project.orders_clean`
),

orders AS (
  SELECT
    period,
    warehouse_id,
    order_id,
    LOGICAL_AND(delivery_status = 'Вчасно і повністю') AS is_otif
  FROM lines
  GROUP BY period, warehouse_id, order_id
),

fill AS (
  SELECT period, warehouse_id,
         SUM(cases_delivered) / SUM(cases_ordered) AS fill_rate
  FROM lines
  GROUP BY period, warehouse_id
),

otif AS (
  SELECT period, warehouse_id,
         COUNTIF(is_otif) / COUNT(*) AS otif_rate,
         COUNT(*) AS orders
  FROM orders
  GROUP BY period, warehouse_id
)

SELECT
  f.period,
  f.warehouse_id,
  w.city,
  ROUND(f.fill_rate * 100, 1) AS fill_rate_pct,
  ROUND(o.otif_rate * 100, 1) AS otif_pct,
  o.orders
FROM fill AS f
JOIN otif AS o USING (period, warehouse_id)
JOIN `cchbc_project.warehouses` AS w USING (warehouse_id)
ORDER BY f.period, otif_pct DESC;

-- ======================================================================
-- А32. Питання 6: дефіцити за складами (inventory_weekly)
-- ======================================================================
SELECT
  CASE
    WHEN week_start >= '2026-11-02' THEN '3_відновлення'
    WHEN week_start >= '2026-08-31' THEN '2_атака'
    ELSE '1_звичайний'
  END AS period,
  i.warehouse_id,
  w.city,
  ROUND(AVG(i.stockout_flag) * 100, 1) AS stockout_weeks_pct,
  SUM(i.demand_cases - i.shipped_cases) AS lost_cases,
  ROUND(SUM(i.demand_cases - i.shipped_cases) / SUM(i.demand_cases) * 100, 1) AS lost_demand_pct
FROM `cchbc_project.inventory_weekly` AS i
JOIN `cchbc_project.warehouses` AS w USING (warehouse_id)
GROUP BY period, i.warehouse_id, w.city
ORDER BY period, stockout_weeks_pct DESC;

-- ======================================================================
-- А33. Питання 6: дефіцити за типом тари
-- ======================================================================
SELECT
  CASE
    WHEN i.week_start >= '2026-11-02' THEN '3_відновлення'
    WHEN i.week_start >= '2026-08-31' THEN '2_атака'
    ELSE '1_звичайний'
  END AS period,
  pr.pack_type,
  ROUND(AVG(i.stockout_flag) * 100, 1) AS stockout_weeks_pct,
  ROUND(SUM(i.demand_cases - i.shipped_cases) / SUM(i.demand_cases) * 100, 1) AS lost_demand_pct
FROM `cchbc_project.inventory_weekly` AS i
JOIN `cchbc_project.products` AS pr USING (sku_id)
GROUP BY period, pr.pack_type
ORDER BY pr.pack_type, period;
