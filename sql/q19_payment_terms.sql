-- Бізнес-питання 19. Скільки коштує компанії відтермінування оплати?
-- Google BigQuery, датасет cchbc_project. Номери запитів відповідають додатку А звіту.

-- ======================================================================
-- А75. Питання 19: вартість відтермінування оплати за каналами
-- ======================================================================
SELECT
  o.channel,
  ROUND(SUM(o.net_revenue_uah) / 1e6, 1) AS revenue_mln,
  ROUND(SUM(o.net_revenue_uah * c.payment_terms_days) / SUM(o.net_revenue_uah), 1) AS avg_payment_days,
  ROUND(SUM(o.gross_profit_uah) / SUM(o.net_revenue_uah) * 100, 1) AS gross_margin_pct,
  ROUND(SUM(o.net_revenue_uah * c.payment_terms_days / 365 * 0.20) / 1e6, 1) AS financing_cost_mln,
  ROUND(SUM(o.net_revenue_uah * c.payment_terms_days / 365 * 0.20) / SUM(o.net_revenue_uah) * 100, 1) AS financing_cost_pct,
  ROUND((SUM(o.gross_profit_uah) - SUM(o.net_revenue_uah * c.payment_terms_days / 365 * 0.20))
        / SUM(o.net_revenue_uah) * 100, 1) AS margin_after_financing_pct
FROM `cchbc_project.orders_clean` AS o
JOIN `cchbc_project.customers` AS c USING (customer_id)
WHERE EXTRACT(YEAR FROM o.order_date) = 2026
GROUP BY o.channel
ORDER BY margin_after_financing_pct;

-- ======================================================================
-- А76. Питання 19: сценарій відтермінування не більше 30 днів
-- ======================================================================
SELECT
  c.payment_terms_days,
  COUNT(DISTINCT c.customer_id) AS n_customers,
  STRING_AGG(DISTINCT o.channel, ', ') AS channels,
  ROUND(SUM(o.net_revenue_uah) / 1e6, 1) AS revenue_mln,
  ROUND(SUM(o.net_revenue_uah * c.payment_terms_days / 365 * 0.20) / 1e6, 1) AS financing_cost_mln,
  ROUND(SUM(o.net_revenue_uah * LEAST(c.payment_terms_days, 30) / 365 * 0.20) / 1e6, 1) AS cost_if_max_30_days_mln,
  ROUND(SUM(o.net_revenue_uah * (c.payment_terms_days - LEAST(c.payment_terms_days, 30)) / 365 * 0.20) / 1e6, 1) AS saving_mln
FROM `cchbc_project.orders_clean` AS o
JOIN `cchbc_project.customers` AS c USING (customer_id)
WHERE EXTRACT(YEAR FROM o.order_date) = 2026
GROUP BY c.payment_terms_days
ORDER BY c.payment_terms_days;
