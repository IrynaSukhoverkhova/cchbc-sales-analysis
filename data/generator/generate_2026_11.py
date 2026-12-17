"""Synthetic November 2026 orders, built from November 2025 lines with the same model assumptions.
Scenario: plant lines restored after the attack (PET 100%, CAN ~90%), a few retail/HoReCa customers lost."""
import numpy as np, pandas as pd

rng = np.random.default_rng(1126)
SRC = "/home/claude/v4_fixed/"
raw = pd.read_csv(SRC + "orders_raw.csv", encoding="utf-8-sig").drop_duplicates()
prod = pd.read_csv(SRC + "products.csv", encoding="utf-8-sig").set_index("sku_id")
cust = pd.read_csv(SRC + "customers.csv", encoding="utf-8-sig", parse_dates=["contract_start", "contract_end"]).set_index("customer_id")

# November 2025 lines (+ 1 Dec 2025, which maps to Monday 30 Nov 2026), cleaned with the same rules as orders_clean
nov = raw[(raw.order_date >= "2025-11-01") & (raw.order_date <= "2025-12-01")].copy()
nov["sku_id"] = nov.sku_id.str.strip().str.upper()
nov["channel"] = nov.customer_id.map(cust.channel)
nov["cases_ordered"] = nov.cases_ordered.abs()
typo = (nov.cases_ordered % 100 == 0) & (((nov.cases_delivered > 0) & (nov.cases_ordered > 20 * nov.cases_delivered))
                                         | ((nov.cases_delivered == 0) & (nov.cases_ordered >= 10000)))
nov.loc[typo, "cases_ordered"] //= 100
g = nov.gross_revenue_uah
nov["discount_pct"] = nov.discount_pct.fillna((1 - nov.net_revenue_uah / g.where(g != 0)).round(3))
nov["discount_pct"] = nov.discount_pct.fillna(nov.groupby("channel").discount_pct.transform("mean").round(3))
nov["net_revenue_uah"] = nov.net_revenue_uah.fillna((g * (1 - nov.discount_pct)).round(2))
nov["logistics_cost_uah"] = nov.logistics_cost_uah.fillna(nov.net_revenue_uah - nov.cogs_uah - nov.gross_profit_uah)
nov["delivery_status"] = nov.delivery_status.where(nov.delivery_status.notna(),
                                                   np.where(nov.actual_delivery_date.isna(), "Скасовано", "Неповна поставка"))
base_nov25 = nov[nov.order_date <= "2025-11-30"]

# customers still active in November 2026
end = nov.customer_id.map(cust.contract_end)
nov = nov[end.isna() | (end >= "2026-11-30")]

cat = nov.sku_id.map(prod.category)
pack = nov.sku_id.map(prod.pack_type)
trend = cat.map({"Газовані напої": .97, "Вода": 1.02, "Енергетики": 1.10, "Чай": 1.05, "Соки": .94,
                 "Ізотоніки": 1.04, "Холодна кава": 1.45, "Слабоалкогольні (RTD)": 1.15})
recovery = nov.channel.map({"Традиційна роздріб": .95, "HoReCa": .95, "АЗС": .96,
                            "Непрямі дистриб'ютори": 1.0, "Сучасна роздріб (мережі)": 1.0})
mean = nov.cases_ordered * trend * recovery
new = nov.copy()
new["cases_ordered"] = np.maximum(rng.poisson(mean.clip(lower=0.5)), 1)

fill = (nov.cases_delivered / nov.cases_ordered).values
fill = np.where(pack == "CAN", fill * 0.93, fill)          # can line still at ~90%
cancelled = (nov.delivery_status == "Скасовано").values
new["cases_delivered"] = np.where(cancelled, 0, np.floor(new.cases_ordered * np.clip(fill, 0, 1))).astype(int)

shift = pd.Timedelta(days=364)                              # same weekday one year later
for c in ["order_date", "requested_delivery_date", "actual_delivery_date"]:
    new[c] = (pd.to_datetime(nov[c]) + shift).dt.strftime("%Y-%m-%d")
new.loc[cancelled, "actual_delivery_date"] = None

units = new.sku_id.map(prod.units_per_case); vol = new.sku_id.map(prod.volume_l)
new["volume_liters"] = (new.cases_delivered * units * vol).round(2)
new["list_price_case_uah"] = (nov.list_price_case_uah * 1.07).round(2)
new["gross_revenue_uah"] = (new.cases_delivered * new.list_price_case_uah).round(2)
new["net_revenue_uah"] = (new.gross_revenue_uah * (1 - new.discount_pct)).round(2)
new["cogs_uah"] = (new.cases_delivered * new.sku_id.map(prod.cogs_case_2024_uah) * 1.12).round(2)
log_per_case = (nov.logistics_cost_uah / nov.cases_delivered.replace(0, np.nan)).fillna(0)
new["logistics_cost_uah"] = (new.cases_delivered * log_per_case * (1.15 / 1.08)).round(2)
new["gross_profit_uah"] = (new.net_revenue_uah - new.cogs_uah - new.logistics_cost_uah).round(2)

full = new.cases_delivered == new.cases_ordered
on_time = pd.to_datetime(new.actual_delivery_date) <= pd.to_datetime(new.requested_delivery_date)
new["delivery_status"] = np.select([cancelled, full & on_time, full & ~on_time, ~full & on_time],
                                   ["Скасовано", "Вчасно і повністю", "Із запізненням", "Неповна поставка"],
                                   "Із запізненням і неповна")
new["promo_flag"] = 0
new["promo_id"] = None

# new order ids continuing the numbering
ids = {old: f"ORD{28602 + i + 1:06d}" for i, old in enumerate(new.sort_values("order_date").order_id.unique())}
new["order_id"] = new.order_id.map(ids)

cols = ["order_id", "order_date", "customer_id", "warehouse_id", "sku_id", "channel",
        "cases_ordered", "cases_delivered", "volume_liters", "list_price_case_uah", "discount_pct",
        "promo_flag", "promo_id", "gross_revenue_uah", "net_revenue_uah", "cogs_uah", "logistics_cost_uah",
        "gross_profit_uah", "requested_delivery_date", "actual_delivery_date", "delivery_status"]
new = new[cols].sort_values(["order_date", "order_id"])
new.to_csv("/home/claude/orders_2026_11.csv", index=False, encoding="utf-8")

print("rows", len(new), "orders", new.order_id.nunique(), "dates", new.order_date.min(), new.order_date.max())
print("net mln", round(new.net_revenue_uah.sum() / 1e6, 1), "vol mln l", round(new.volume_liters.sum() / 1e6, 2),
      "gp mln", round(new.gross_profit_uah.sum() / 1e6, 1),
      "margin", round(new.gross_profit_uah.sum() / new.net_revenue_uah.sum() * 100, 1),
      "fill", round(new.cases_delivered.sum() / new.cases_ordered.sum(), 3))
print("Nov 2025 net", round(base_nov25.net_revenue_uah.sum() / 1e6, 1), "vol", round(base_nov25.volume_liters.sum() / 1e6, 2))
