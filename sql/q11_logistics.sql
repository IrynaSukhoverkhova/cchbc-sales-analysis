-- Бізнес-питання 11. Скільки коштує логістика і де вона з'їдає маржу?
-- Google BigQuery, датасет cchbc_project. Номери запитів відповідають додатку А звіту.

-- ======================================================================
-- А55. Питання 11: логістика за складами
-- ======================================================================
SELECT
  o.warehouse_id,
  w.city,
  w.distance_from_hub_km,
  ROUND(SUM(o.logistics_cost_uah) / 1e6, 1) AS logistics_mln,
  ROUND(SUM(o.logistics_cost_uah) / SUM(o.cases_delivered), 2) AS logistics_per_case,
  ROUND(SUM(o.logistics_cost_uah) / SUM(o.volume_liters), 2) AS logistics_per_liter,
  ROUND(SUM(o.logistics_cost_uah) / SUM(o.net_revenue_uah) * 100, 1) AS logistics_share_pct,
  ROUND(SUM(o.gross_profit_uah) / SUM(o.net_revenue_uah) * 100, 1) AS gross_margin_pct
FROM `cchbc_project.orders_clean` AS o
JOIN `cchbc_project.warehouses` AS w USING (warehouse_id)
GROUP BY o.warehouse_id, w.city, w.distance_from_hub_km
ORDER BY w.distance_from_hub_km;

-- ======================================================================
-- А56. Питання 11: логістика за розміром замовлення
-- ======================================================================
WITH orders AS (
  SELECT
    order_id,
    SUM(cases_delivered) AS cases,
    SUM(logistics_cost_uah) AS logistics,
    SUM(net_revenue_uah) AS revenue
  FROM `cchbc_project.orders_clean`
  WHERE cases_delivered > 0
  GROUP BY order_id
)
SELECT
  CASE
    WHEN cases <= 20 THEN '1) до 20 кейсів'
    WHEN cases <= 50 THEN '2) 21-50'
    WHEN cases <= 100 THEN '3) 51-100'
    WHEN cases <= 300 THEN '4) 101-300'
    ELSE '5) понад 300'
  END AS order_size,
  COUNT(*) AS n_orders,
  ROUND(COUNT(*) / SUM(COUNT(*)) OVER () * 100, 1) AS orders_pct,
  ROUND(SUM(cases) / SUM(SUM(cases)) OVER () * 100, 1) AS cases_pct,
  ROUND(SUM(logistics) / SUM(cases), 2) AS logistics_per_case,
  ROUND(SUM(logistics) / SUM(revenue) * 100, 1) AS logistics_share_pct
FROM orders
GROUP BY order_size
ORDER BY order_size;

-- ======================================================================
-- А57. Питання 11: логістика за каналами
-- ======================================================================
SELECT
  channel,
  COUNT(DISTINCT order_id) AS n_orders,
  ROUND(SUM(cases_delivered) / COUNT(DISTINCT order_id), 1) AS avg_cases_per_order,
  ROUND(SUM(logistics_cost_uah) / SUM(cases_delivered), 2) AS logistics_per_case,
  ROUND(SUM(logistics_cost_uah) / SUM(net_revenue_uah) * 100, 1) AS logistics_share_pct
FROM `cchbc_project.orders_clean`
WHERE cases_delivered > 0
GROUP BY channel
ORDER BY logistics_per_case;

-- ======================================================================
-- А58. Питання 11: структура кейса по роках
-- ======================================================================
SELECT
  EXTRACT(YEAR FROM order_date) AS year,
  ROUND(SUM(logistics_cost_uah) / 1e6, 1) AS logistics_mln,
  ROUND(SUM(logistics_cost_uah) / SUM(cases_delivered), 2) AS logistics_per_case,
  ROUND(SUM(net_revenue_uah) / SUM(cases_delivered), 2) AS price_per_case,
  ROUND(SUM(cogs_uah) / SUM(cases_delivered), 2) AS cogs_per_case,
  ROUND(SUM(gross_profit_uah) / SUM(cases_delivered), 2) AS gp_per_case,
  ROUND(SUM(logistics_cost_uah) / SUM(net_revenue_uah) * 100, 1) AS logistics_share_pct,
  ROUND(SUM(gross_profit_uah) / SUM(net_revenue_uah) * 100, 1) AS gross_margin_pct
FROM `cchbc_project.orders_clean`
WHERE cases_delivered > 0
GROUP BY year
ORDER BY year;
