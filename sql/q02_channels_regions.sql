-- Бізнес-питання 2. Які канали та регіони дають найбільше виручки й маржі?
-- Google BigQuery, датасет cchbc_project. Номери запитів відповідають додатку А звіту.

-- ======================================================================
-- А20. Питання 2: канали збуту
-- ======================================================================
SELECT
  channel,
  ROUND(SUM(net_revenue_uah) / 1e6, 1)                                     AS net_revenue_mln,
  ROUND(SUM(net_revenue_uah) / SUM(SUM(net_revenue_uah)) OVER () * 100, 1)  AS revenue_share_pct,
  ROUND(SUM(gross_profit_uah) / SUM(net_revenue_uah) * 100, 1)              AS gross_margin_pct,
  ROUND((1 - SUM(net_revenue_uah) / SUM(gross_revenue_uah)) * 100, 1)       AS discount_pct,
  ROUND(SUM(logistics_cost_uah) / SUM(cases_delivered), 1)                  AS logistics_per_case
FROM `cchbc_project.orders_clean`
GROUP BY channel
ORDER BY net_revenue_mln DESC;

-- ======================================================================
-- А21. Питання 2: регіони (JOIN з customers)
-- ======================================================================
SELECT
  c.macro_region,
  ROUND(SUM(o.net_revenue_uah) / 1e6, 1)                                       AS net_revenue_mln,
  ROUND(SUM(o.net_revenue_uah) / SUM(SUM(o.net_revenue_uah)) OVER () * 100, 1)  AS revenue_share_pct,
  ROUND(SUM(o.gross_profit_uah) / SUM(o.net_revenue_uah) * 100, 1)              AS gross_margin_pct,
  ROUND((1 - SUM(o.net_revenue_uah) / SUM(o.gross_revenue_uah)) * 100, 1)       AS discount_pct,
  ROUND(SUM(o.logistics_cost_uah) / SUM(o.cases_delivered), 1)                  AS logistics_per_case
FROM `cchbc_project.orders_clean` AS o
JOIN `cchbc_project.customers` AS c USING (customer_id)
GROUP BY c.macro_region
ORDER BY net_revenue_mln DESC;

-- ======================================================================
-- А22. Питання 2: зведена таблиця маржі регіон × канал (умовна агрегація)
-- ======================================================================
SELECT
  c.macro_region,
  ROUND(SUM(IF(o.channel = "Непрямі дистриб'ютори",   o.gross_profit_uah, 0))
      / SUM(IF(o.channel = "Непрямі дистриб'ютори",   o.net_revenue_uah, 0)) * 100, 1) AS distributors,
  ROUND(SUM(IF(o.channel = 'Сучасна роздріб (мережі)', o.gross_profit_uah, 0))
      / SUM(IF(o.channel = 'Сучасна роздріб (мережі)', o.net_revenue_uah, 0)) * 100, 1) AS chains,
  ROUND(SUM(IF(o.channel = 'Традиційна роздріб',       o.gross_profit_uah, 0))
      / SUM(IF(o.channel = 'Традиційна роздріб',       o.net_revenue_uah, 0)) * 100, 1) AS traditional,
  ROUND(SUM(IF(o.channel = 'HoReCa',                   o.gross_profit_uah, 0))
      / SUM(IF(o.channel = 'HoReCa',                   o.net_revenue_uah, 0)) * 100, 1) AS horeca,
  ROUND(SUM(IF(o.channel = 'АЗС',                      o.gross_profit_uah, 0))
      / SUM(IF(o.channel = 'АЗС',                      o.net_revenue_uah, 0)) * 100, 1) AS petrol,
  ROUND(SUM(o.gross_profit_uah) / SUM(o.net_revenue_uah) * 100, 1)                     AS total
FROM `cchbc_project.orders_clean` AS o
JOIN `cchbc_project.customers` AS c USING (customer_id)
GROUP BY c.macro_region
ORDER BY total DESC;
