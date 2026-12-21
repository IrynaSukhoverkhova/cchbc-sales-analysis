-- Бізнес-питання 3. Які бренди та категорії ростуть, а які падають?
-- Google BigQuery, датасет cchbc_project. Номери запитів відповідають додатку А звіту.

-- ======================================================================
-- А23. Питання 3: обсяг за роками - категорії
-- ======================================================================
SELECT
  pr.category,
  ROUND(SUM(IF(EXTRACT(YEAR FROM o.order_date) = 2024, o.volume_liters, 0)) / 1e6, 2) AS vol_2024_mln_l,
  ROUND(SUM(IF(EXTRACT(YEAR FROM o.order_date) = 2025, o.volume_liters, 0)) / 1e6, 2) AS vol_2025_mln_l,
  ROUND(SUM(IF(EXTRACT(YEAR FROM o.order_date) = 2026, o.volume_liters, 0)) / 1e6, 2) AS vol_2026_mln_l,
  ROUND((SUM(IF(EXTRACT(YEAR FROM o.order_date) = 2026, o.volume_liters, 0))
       / SUM(IF(EXTRACT(YEAR FROM o.order_date) = 2025, o.volume_liters, 0)) - 1) * 100, 1) AS growth_2026_pct,
  ROUND((SUM(IF(EXTRACT(YEAR FROM o.order_date) = 2026, o.volume_liters, 0))
       - SUM(IF(EXTRACT(YEAR FROM o.order_date) = 2025, o.volume_liters, 0))) / 1e6, 2) AS change_mln_l
FROM `cchbc_project.orders_clean` AS o
JOIN `cchbc_project.products` AS pr USING (sku_id)
GROUP BY pr.category
ORDER BY growth_2026_pct DESC;

-- ======================================================================
-- А24. Питання 3: обсяг за роками - бренди
-- ======================================================================
SELECT
  pr.brand,
  ROUND(SUM(IF(EXTRACT(YEAR FROM o.order_date) = 2024, o.volume_liters, 0)) / 1e6, 2) AS vol_2024_mln_l,
  ROUND(SUM(IF(EXTRACT(YEAR FROM o.order_date) = 2025, o.volume_liters, 0)) / 1e6, 2) AS vol_2025_mln_l,
  ROUND(SUM(IF(EXTRACT(YEAR FROM o.order_date) = 2026, o.volume_liters, 0)) / 1e6, 2) AS vol_2026_mln_l,
  ROUND((SUM(IF(EXTRACT(YEAR FROM o.order_date) = 2026, o.volume_liters, 0))
       / SUM(IF(EXTRACT(YEAR FROM o.order_date) = 2025, o.volume_liters, 0)) - 1) * 100, 1) AS growth_2026_pct,
  ROUND((SUM(IF(EXTRACT(YEAR FROM o.order_date) = 2026, o.volume_liters, 0))
       - SUM(IF(EXTRACT(YEAR FROM o.order_date) = 2025, o.volume_liters, 0))) / 1e6, 2) AS change_mln_l
FROM `cchbc_project.orders_clean` AS o
JOIN `cchbc_project.products` AS pr USING (sku_id)
GROUP BY pr.brand
ORDER BY growth_2026_pct DESC;
