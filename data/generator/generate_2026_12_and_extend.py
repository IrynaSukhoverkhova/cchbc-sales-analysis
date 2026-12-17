"""Extend the synthetic dataset (v4) with November–December 2026. Rows up to 31 Oct 2026 stay byte-identical.
November = /home/claude/orders_2026_11.csv (already sent). December built the same way from December 2025.
Scenario for December: all plant lines incl. CAN back at 100%."""
import os, shutil
import numpy as np, pandas as pd

SRC = "/home/claude/v4_fixed/"
OUT = "/home/claude/data_v5/"
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(1226)
rd = lambda f: pd.read_csv(SRC + f, encoding="utf-8-sig")

raw = rd("orders_raw.csv").drop_duplicates()
prod = rd("products.csv").set_index("sku_id")
cust = rd("customers.csv").set_index("customer_id")
cust["contract_end"] = pd.to_datetime(cust.contract_end)
wh = rd("warehouses.csv").set_index("warehouse_id")

# ------------------------------------------------------------------ December orders
def clean(df):
    df = df.copy()
    df["sku_id"] = df.sku_id.str.strip().str.upper()
    df["channel"] = df.customer_id.map(cust.channel)
    df["cases_ordered"] = df.cases_ordered.abs()
    typo = (df.cases_ordered % 100 == 0) & (((df.cases_delivered > 0) & (df.cases_ordered > 20 * df.cases_delivered))
                                            | ((df.cases_delivered == 0) & (df.cases_ordered >= 10000)))
    df.loc[typo, "cases_ordered"] //= 100
    g = df.gross_revenue_uah
    df["discount_pct"] = df.discount_pct.fillna((1 - df.net_revenue_uah / g.where(g != 0)).round(3))
    df["discount_pct"] = df.discount_pct.fillna(df.groupby("channel").discount_pct.transform("mean").round(3))
    df["net_revenue_uah"] = df.net_revenue_uah.fillna((g * (1 - df.discount_pct)).round(2))
    df["logistics_cost_uah"] = df.logistics_cost_uah.fillna(df.net_revenue_uah - df.cogs_uah - df.gross_profit_uah)
    df["delivery_status"] = df.delivery_status.where(df.delivery_status.notna(),
                                                     np.where(df.actual_delivery_date.isna(), "Скасовано", "Неповна поставка"))
    return df

dec = clean(raw[(raw.order_date >= "2025-12-02") & (raw.order_date <= "2025-12-31")])
dec["shift"] = 364                                                   # 2 Dec 2025 (Tue) -> 1 Dec 2026 (Tue) ... 31 Dec -> 30 Dec
extra = dec[dec.order_date == "2025-12-31"].copy()                   # 31 Dec 2026 (Thu): last pre-holiday day, modelled on 31 Dec 2025
extra["shift"] = 365
extra["order_id"] = extra.order_id + "_b"
dec = pd.concat([dec, extra])
end = dec.customer_id.map(cust.contract_end)
dec = dec[end.isna() | (end >= "2026-12-31")]

cat = dec.sku_id.map(prod.category)
trend = cat.map({"Газовані напої": .97, "Вода": 1.02, "Енергетики": 1.10, "Чай": 1.05, "Соки": .94,
                 "Ізотоніки": 1.04, "Холодна кава": 1.40, "Слабоалкогольні (RTD)": 1.15})
recovery = dec.channel.map({"Традиційна роздріб": .97, "HoReCa": .97, "АЗС": .98,
                            "Непрямі дистриб'ютори": 1.0, "Сучасна роздріб (мережі)": 1.0})
new = dec.copy()
new["cases_ordered"] = np.maximum(rng.poisson((dec.cases_ordered * trend * recovery).clip(lower=0.5)), 1)
fill = np.clip((dec.cases_delivered / dec.cases_ordered).values, 0, 1)
cancelled = (dec.delivery_status == "Скасовано").values
new["cases_delivered"] = np.where(cancelled, 0, np.floor(new.cases_ordered * fill)).astype(int)
for c in ["order_date", "requested_delivery_date", "actual_delivery_date"]:
    new[c] = (pd.to_datetime(dec[c]) + pd.to_timedelta(dec["shift"], unit="D")).dt.strftime("%Y-%m-%d")
new.loc[cancelled, "actual_delivery_date"] = None
units, vol = new.sku_id.map(prod.units_per_case), new.sku_id.map(prod.volume_l)
new["volume_liters"] = (new.cases_delivered * units * vol).round(2)
new["list_price_case_uah"] = (dec.list_price_case_uah * 1.07).round(2)
new["gross_revenue_uah"] = (new.cases_delivered * new.list_price_case_uah).round(2)
new["net_revenue_uah"] = (new.gross_revenue_uah * (1 - new.discount_pct)).round(2)
new["cogs_uah"] = (new.cases_delivered * new.sku_id.map(prod.cogs_case_2024_uah) * 1.12).round(2)
lpc = (dec.logistics_cost_uah / dec.cases_delivered.replace(0, np.nan)).fillna(0)
new["logistics_cost_uah"] = (new.cases_delivered * lpc * (1.15 / 1.08)).round(2)
new["gross_profit_uah"] = (new.net_revenue_uah - new.cogs_uah - new.logistics_cost_uah).round(2)
full = new.cases_delivered == new.cases_ordered
on_time = pd.to_datetime(new.actual_delivery_date) <= pd.to_datetime(new.requested_delivery_date)
new["delivery_status"] = np.select([cancelled, full & on_time, full & ~on_time, ~full & on_time],
                                   ["Скасовано", "Вчасно і повністю", "Із запізненням", "Неповна поставка"],
                                   "Із запізненням і неповна")
new["promo_flag"], new["promo_id"] = 0, None

nov = pd.read_csv("/home/claude/orders_2026_11.csv")
start_id = int(nov.order_id.str[3:].astype(int).max())
ids = {old: f"ORD{start_id + i + 1:06d}" for i, old in enumerate(new.sort_values("order_date").order_id.unique())}
new["order_id"] = new.order_id.map(ids)
cols = list(nov.columns)
decem = new[cols].sort_values(["order_date", "order_id"])
decem.to_csv(OUT + "orders_2026_12.csv", index=False, encoding="utf-8")
shutil.copy("/home/claude/orders_2026_11.csv", OUT + "orders_2026_11.csv")
nd = pd.concat([nov, decem], ignore_index=True)

# orders_raw = old raw (unchanged, incl. its data-quality issues) + clean Nov–Dec rows
raw_old = rd("orders_raw.csv")
pd.concat([raw_old, nd[raw_old.columns]], ignore_index=True).to_csv(OUT + "orders_raw.csv", index=False, encoding="utf-8-sig")

# ------------------------------------------------------------------ monthly summary
nd2 = nd.merge(prod[["brand", "category"]], left_on="sku_id", right_index=True)
nd2["macro_region"] = nd2.customer_id.map(cust.macro_region)
nd2["month"] = nd2.order_date.str[:7]
summ_new = nd2.groupby(["month", "macro_region", "channel", "category", "brand"], as_index=False)[
    ["cases_ordered", "cases_delivered", "volume_liters", "gross_revenue_uah", "net_revenue_uah",
     "cogs_uah", "logistics_cost_uah", "gross_profit_uah"]].sum().round(2)
summ = rd("orders_monthly_summary.csv")
pd.concat([summ, summ_new[summ.columns]], ignore_index=True).to_csv(OUT + "orders_monthly_summary.csv", index=False, encoding="utf-8-sig")

# ------------------------------------------------------------------ sales plan (Nov–Dec 2026 = last year's fact × ~1.08)
ly = clean(raw[(raw.order_date >= "2025-11-01") & (raw.order_date <= "2025-12-31")])
ly = ly.merge(prod[["category"]], left_on="sku_id", right_index=True)
ly["month"] = (pd.to_datetime(ly.order_date) + pd.DateOffset(years=1)).dt.strftime("%Y-%m")
active = ly.customer_id.map(cust.contract_end)
ly = ly[active.isna() | (active >= "2026-11-01")]
plan_new = ly.groupby(["month", "customer_id", "category"], as_index=False).cases_ordered.sum()
plan_new["plan_cases"] = (plan_new.cases_ordered * rng.normal(1.08, .06, len(plan_new))).round().astype(int)
plan = rd("sales_plan_monthly.csv")
pd.concat([plan, plan_new[plan.columns]], ignore_index=True).to_csv(OUT + "sales_plan_monthly.csv", index=False, encoding="utf-8-sig")

# ------------------------------------------------------------------ external factors (last year's value + noise; winter outages)
ext = rd("external_factors_monthly.csv")
base = ext[ext.month.isin(["2025-11", "2025-12"])].copy()
base["month"] = base.month.str.replace("2025", "2026")
base["avg_temp_c"] = (base.avg_temp_c + rng.normal(0, 1.2, len(base))).round(1)
base["power_outage_hours"] = (base.power_outage_hours * rng.uniform(.8, 1.2, len(base))).round(0)
pd.concat([ext, base], ignore_index=True).to_csv(OUT + "external_factors_monthly.csv", index=False, encoding="utf-8-sig")

# ------------------------------------------------------------------ inventory weekly (continue the stock simulation)
inv = rd("inventory_weekly.csv")
nd["week"] = pd.to_datetime(nd.order_date).dt.to_period("W-SUN").dt.start_time.dt.strftime("%Y-%m-%d")
wk = nd.groupby(["warehouse_id", "sku_id", "week"])[["cases_ordered", "cases_delivered"]].sum()
last = inv[inv.week_start == inv.week_start.max()].set_index(["warehouse_id", "sku_id"])
weeks = pd.date_range("2026-11-02", "2026-12-28", freq="7D").strftime("%Y-%m-%d")
rows = []
for (w, s), r in last.iterrows():
    stock = int(r.closing_stock_cases)
    for week in weeks:
        dmd, shp = wk.loc[(w, s, week)].values if (w, s, week) in wk.index else (0, 0)
        need = max(int(shp) - stock, 0)
        inbound = int(need + max(shp, 1) * rng.uniform(1.0, 1.35))        # rebuild buffer after the crisis
        closing = stock + inbound - int(shp)
        rows.append((w, s, week, stock, inbound, int(dmd), int(shp), closing, int(shp < dmd)))
        stock = closing
inv_new = pd.DataFrame(rows, columns=inv.columns)
pd.concat([inv, inv_new], ignore_index=True).to_csv(OUT + "inventory_weekly.csv", index=False, encoding="utf-8-sig")

# ------------------------------------------------------------------ plant output weekly
plant = rd("plant_output_weekly.csv")
cap = plant.groupby("line_group").capacity_cases.first()
inv_all = pd.concat([inv, inv_new])
inv_all["pack"] = inv_all.sku_id.map(prod.pack_type)
out = inv_all[inv_all.week_start >= "2026-10-26"].groupby(["week_start", "pack"]).inbound_cases.sum().reset_index()
out = out[out.week_start <= "2026-12-21"]
prow = []
for _, r in out.iterrows():
    w, pk = r.week_start, r.pack
    can_partial = pk == "CAN" and w < "2026-12-01"
    down = round(168 * 0.10 + rng.uniform(0, 4), 1) if can_partial else round(rng.uniform(0, 8) + (rng.uniform(4, 20) if w >= "2026-11-01" else 0), 1)
    reason = "Відновлювальні роботи після атаки" if can_partial else "Відключення електроенергії + планове ТО"
    prow.append((w, pk, cap[pk], int(r.inbound_cases * rng.uniform(1.0, 1.04)), int(r.inbound_cases), down, reason))
plant_new = pd.DataFrame(prow, columns=plant.columns)
pd.concat([plant, plant_new], ignore_index=True).to_csv(OUT + "plant_output_weekly.csv", index=False, encoding="utf-8-sig")

# ------------------------------------------------------------------ coolers: Nov–Dec 2026 from each cooler's Oct 2026
cp = rd("cooler_performance_monthly.csv")
coolers = rd("coolers.csv")
season = {m: cp[cp.month == f"2025-{m}"].cooler_sales_cases.mean() / cp[cp.month == "2025-10"].cooler_sales_cases.mean() for m in ("11", "12")}
octo = cp[cp.month == "2026-10"].copy()
rem = coolers.set_index("cooler_id").removal_date
octo = octo[octo.cooler_id.map(rem).isna() | (octo.cooler_id.map(rem) > "2026-12-31")]
crow = []
for m, days in (("11", 30), ("12", 31)):
    x = octo.copy()
    x["month"] = f"2026-{m}"
    recover = 1 / 0.86 * (0.97 if m == "11" else 1.0)          # purity recovers after the crisis
    x["purity_pct"] = (x.purity_pct * recover).clip(upper=100).round(1)
    x["planogram_compliance_pct"] = (x.planogram_compliance_pct * recover).clip(upper=100).round(1)
    k = season[m] * recover * rng.lognormal(0, .12, len(x)) * days / 31
    for c in ["cooler_sales_cases", "cooler_sales_liters", "cooler_net_revenue_uah", "cooler_gross_profit_uah"]:
        x[c] = (x[c] * k).round(2 if "uah" in c else 1)
    x["active_days"] = days
    brk = rng.random(len(x)) < .03
    x["breakdown_flag"] = brk.astype(int)
    x["downtime_days"] = (rng.uniform(.5, 2.5, len(x)) + np.where(brk, rng.integers(2, 11, len(x)), 0)).round(1)
    x["service_cost_uah"] = (x.service_cost_uah.where(x.breakdown_flag == 0, x.service_cost_uah) + np.where(brk, rng.uniform(1500, 6000, len(x)), 0)).round(2)
    crow.append(x)
pd.concat([cp] + crow, ignore_index=True).to_csv(OUT + "cooler_performance_monthly.csv", index=False, encoding="utf-8-sig")

# ------------------------------------------------------------------ events
ev = rd("events.csv")
ev.loc[ev.event_id == "E07", "end_date"] = "2026-11-30"
ev = pd.concat([ev, pd.DataFrame([("E08", "2026-12-01", "", "Відновлення",
                                   "Повне відновлення всіх ліній, включно з лінією банок (CAN 100%)", "Сценарне припущення")],
                                 columns=ev.columns)], ignore_index=True)
ev.to_csv(OUT + "events.csv", index=False, encoding="utf-8-sig")

# ------------------------------------------------------------------ unchanged tables
for f in ["customers.csv", "products.csv", "warehouses.csv", "promos.csv", "coolers.csv",
          "ab_test_b2b_app.csv", "ab_test_promo_10plus1.csv"]:
    shutil.copy(SRC + f, OUT + f)

print("Dec rows", len(decem), "net", round(decem.net_revenue_uah.sum() / 1e6, 1), "vol", round(decem.volume_liters.sum() / 1e6, 2),
      "fill", round(decem.cases_delivered.sum() / decem.cases_ordered.sum(), 3),
      "dates", decem.order_date.min(), decem.order_date.max())
print("Dec 2025 clean net", round(dec.net_revenue_uah.sum() / 1e6, 1))
print("raw rows", len(raw_old) + len(nd), "inv new", len(inv_new), "plant new", len(plant_new), "cooler new", sum(len(c) for c in crow),
      "plan new", len(plan_new))
