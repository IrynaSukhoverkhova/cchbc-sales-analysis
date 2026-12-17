-- Бізнес-питання 7. Скільки виручки втрачено через кризи постачання?
-- Google BigQuery, датасет cchbc_project. Номери запитів відповідають додатку А звіту.

-- ======================================================================
-- А34. Питання 7: недопоставлена виручка за місяцями
-- ======================================================================
SELECT
  FORMAT_DATE('%Y-%m', order_date) AS month,
  ROUND(SUM(net_revenue_uah) / 1e6, 1) AS revenue_mln,
  ROUND(SUM((cases_ordered - cases_delivered) * list_price_case_uah * (1 - discount_pct)) / 1e6, 1) AS undelivered_mln,
  ROUND(SUM((cases_ordered - cases_delivered) * list_price_case_uah * (1 - discount_pct))
      / (SUM(net_revenue_uah)
         + SUM((cases_ordered - cases_delivered) * list_price_case_uah * (1 - discount_pct))) * 100, 1) AS undelivered_share_pct
FROM `cchbc_project.orders_clean`
WHERE order_date >= '2025-01-01'
GROUP BY month
ORDER BY month;

-- ======================================================================
-- А35. Питання 7: відвантаження із запасу складів по тижнях
-- ======================================================================
SELECT
  week_start,
  SUM(opening_stock_cases) AS opening,
  SUM(inbound_cases) AS inbound,
  SUM(shipped_cases) AS shipped,
  SUM(demand_cases) AS demand,
  SUM(closing_stock_cases) AS closing,
  SUM(shipped_cases) - SUM(inbound_cases) AS from_stock
FROM `cchbc_project.inventory_weekly`
WHERE week_start BETWEEN '2026-08-03' AND '2026-12-28'
GROUP BY week_start
ORDER BY week_start;

-- ======================================================================
-- А36. Питання 7: клієнти, які пішли після атаки
-- ======================================================================
SELECT
  c.customer_id,
  c.customer_name,
  c.channel,
  c.churn_reason,
  c.contract_end,
  ROUND(SUM(o.net_revenue_uah) / 1e6, 2) AS revenue_last_year_mln
FROM `cchbc_project.customers` AS c
LEFT JOIN `cchbc_project.orders_clean` AS o
  ON o.customer_id = c.customer_id
 AND o.order_date BETWEEN '2025-09-01' AND '2026-08-31'
WHERE c.contract_end BETWEEN '2026-09-03' AND '2026-10-31'
GROUP BY c.customer_id, c.customer_name, c.channel, c.churn_reason, c.contract_end
ORDER BY revenue_last_year_mln DESC;
