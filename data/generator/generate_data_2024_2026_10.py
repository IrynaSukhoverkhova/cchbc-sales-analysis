"""Synthetic dataset v2: direct + indirect B2B sales, regional warehouses,
styled after a soft-drinks bottler in Ukraine. ALL NUMBERS ARE FICTIONAL."""
import numpy as np, pandas as pd, sys, os

OUT = sys.argv[1]
rng = np.random.default_rng(2026)
START, END = pd.Timestamp("2024-01-01"), pd.Timestamp("2026-10-31")

# ======================= PRODUCTS =======================
P = [  # brand, flavour, category, pack, volume_l, units/case, retail price/unit 2024
 ("Coca-Cola","Original","Газовані напої","PET",0.5,12,22),("Coca-Cola","Original","Газовані напої","PET",1.0,12,34),
 ("Coca-Cola","Original","Газовані напої","PET",1.5,6,44),("Coca-Cola","Original","Газовані напої","PET",2.0,6,52),
 ("Coca-Cola","Original","Газовані напої","CAN",0.33,24,24),("Coca-Cola","Original","Газовані напої","Glass",0.25,24,20),
 ("Coca-Cola Zero Sugar","Zero","Газовані напої","PET",0.5,12,22),("Coca-Cola Zero Sugar","Zero","Газовані напої","PET",1.0,12,34),
 ("Coca-Cola Zero Sugar","Zero","Газовані напої","CAN",0.33,24,24),
 ("Fanta","Апельсин","Газовані напої","PET",0.5,12,21),("Fanta","Апельсин","Газовані напої","PET",1.0,12,32),
 ("Fanta","Апельсин","Газовані напої","PET",2.0,6,48),("Fanta","Ананас","Газовані напої","PET",1.0,12,32),
 ("Fanta","Апельсин","Газовані напої","CAN",0.33,24,23),
 ("Sprite","Лимон-лайм","Газовані напої","PET",0.5,12,21),("Sprite","Лимон-лайм","Газовані напої","PET",1.0,12,32),
 ("Sprite","Лимон-лайм","Газовані напої","PET",2.0,6,48),
 ("Schweppes","Indian Tonic","Газовані напої","PET",1.0,12,36),("Schweppes","Bitter Lemon","Газовані напої","CAN",0.33,24,27),
 ("BonAqua","Негазована","Вода","PET",0.5,12,14),("BonAqua","Газована","Вода","PET",1.0,12,18),
 ("BonAqua","Негазована","Вода","PET",1.5,6,21),("BonAqua","Сильногазована","Вода","PET",1.5,6,21),
 ("Burn","Original","Енергетики","CAN",0.25,24,34),("Burn","Original","Енергетики","CAN",0.5,12,48),
 ("Burn","Mango","Енергетики","CAN",0.5,12,48),
 ("Monster","Energy","Енергетики","CAN",0.5,12,62),("Monster","Ultra Zero","Енергетики","CAN",0.5,12,62),
 ("FuzeTea","Лимон","Чай","PET",0.5,12,26),("FuzeTea","Персик","Чай","PET",1.0,12,38),
 ("FuzeTea","Манго-ромашка","Чай","PET",1.0,12,38),
 ("Rich","Апельсин","Соки","Tetra",1.0,12,62),("Rich","Яблуко","Соки","Tetra",1.0,12,58),
 ("Rich","Томат","Соки","Tetra",1.0,12,55),
 ("Добрий","Яблуко","Соки","Tetra",1.0,12,44),("Добрий","Мультифрукт","Соки","Tetra",1.0,12,46),
 ("Добрий","Апельсин","Соки","Tetra",0.2,27,16),
 ("Powerade","Ice Storm","Ізотоніки","PET",0.5,12,32),
 ("Costa Coffee","Latte","Холодна кава","CAN",0.25,12,58),("Costa Coffee","Caramel Latte","Холодна кава","CAN",0.25,12,58),
 ("Jack Daniel's & Coca-Cola","Original","Слабоалкогольні (RTD)","CAN",0.33,24,72),
 ("Jack Daniel's & Coca-Cola","Zero Sugar","Слабоалкогольні (RTD)","CAN",0.33,24,72),
]
prod = pd.DataFrame(P, columns=["brand","flavour","category","pack_type","volume_l","units_per_case","rp"])
prod.insert(0,"sku_id",[f"SKU{100+i}" for i in range(len(prod))])
prod["product_name"] = prod.brand+" "+prod.flavour+" "+prod.volume_l.map(lambda v: f"{v:g}")+"л "+prod.pack_type
prod["list_price_case_2024_uah"] = (prod.rp*prod.units_per_case*0.72).round(2)
cogs_share = prod.category.map({"Газовані напої":.52,"Вода":.48,"Енергетики":.58,"Чай":.55,"Соки":.66,
                                "Ізотоніки":.56,"Холодна кава":.62,"Слабоалкогольні (RTD)":.60})
prod["cogs_case_2024_uah"] = (prod.list_price_case_2024_uah*cogs_share*rng.uniform(.95,1.05,len(prod))).round(2)
launch = {"Mango":"2025-04-01","Манго-ромашка":"2025-04-01","Ultra Zero":"2024-09-01",
          "Latte":"2025-03-01","Caramel Latte":"2025-10-01"}
prod["launch_date"] = pd.to_datetime(prod.flavour.map(launch).fillna("2015-01-01"))
prod.loc[(prod.brand=="Jack Daniel's & Coca-Cola")&(prod.flavour=="Original"),"launch_date"]=pd.Timestamp("2024-05-01")
prod.loc[(prod.brand=="Jack Daniel's & Coca-Cola")&(prod.flavour=="Zero Sugar"),"launch_date"]=pd.Timestamp("2025-06-01")
prod["is_alcohol"] = (prod.category=="Слабоалкогольні (RTD)").astype(int)
pop = {"Coca-Cola":10,"Coca-Cola Zero Sugar":3.5,"Fanta":4.5,"Sprite":3.5,"Schweppes":1.2,"BonAqua":4,"Burn":2.2,
       "Monster":1.6,"FuzeTea":2,"Rich":1.5,"Добрий":2.2,"Powerade":0.7,"Costa Coffee":0.9,"Jack Daniel's & Coca-Cola":1.0}
vol_w = {0.25:.7,0.33:.8,0.5:1.0,1.0:1.1,1.5:1.0,2.0:.9,0.2:.6}
prod["_w"] = prod.brand.map(pop)*prod.volume_l.map(vol_w)/prod.groupby("brand").brand.transform("count")
trend = {"Газовані напої":.99,"Вода":1.03,"Енергетики":1.12,"Чай":1.05,"Соки":.95,"Ізотоніки":1.06,
         "Холодна кава":1.30,"Слабоалкогольні (RTD)":1.20}
brand_trend = {"Coca-Cola Zero Sugar":1.18,"Monster":1.25}
NP = len(prod)
A_w = prod._w.values; A_launch = prod.launch_date.values; A_cat = prod.category.values; A_brand = prod.brand.values
A_pack = prod.pack_type.values; A_vol = prod.volume_l.values; A_alc = prod.is_alcohol.values
A_tr = np.array([trend[c]*brand_trend.get(b,1) for c,b in zip(A_cat,A_brand)])
A_price = prod.list_price_case_2024_uah.values; A_cogs = prod.cogs_case_2024_uah.values
# channel affinity for SKUs
def affinity(ch):
    a = np.ones(NP)
    if ch=="HoReCa": a[np.isin(A_pack,["Glass","CAN"])]*=2.2; a[A_vol>=1.5]*=.15; a[A_brand=="Schweppes"]*=2
    if ch=="АЗС": a[A_vol<=0.5]*=2.0; a[A_vol>=1.5]*=.2; a[np.isin(A_cat,["Енергетики","Холодна кава","Ізотоніки"])]*=2.2; a[A_alc==1]=0
    if ch=="Сучасна роздріб (мережі)": a[A_vol>=1.5]*=1.6; a[A_cat=="Соки"]*=1.4
    if ch=="Традиційна роздріб": a[A_cat=="Соки"]*=.7; a[A_cat=="Холодна кава"]*=.5
    return a

# ======================= GEOGRAPHY / WAREHOUSES =======================
WH = [("WH01","Велика Димерка","Київська","Північ",0,420000,9.5e6),("WH02","Львів","Львівська","Захід",560,160000,3.4e6),
      ("WH03","Рівне","Рівненська","Захід",340,90000,2.0e6),("WH04","Вінниця","Вінницька","Центр",290,120000,2.6e6),
      ("WH05","Дніпро","Дніпропетровська","Схід",470,150000,3.3e6),("WH06","Одеса","Одеська","Південь",500,130000,3.0e6),
      ("WH07","Харків","Харківська","Схід",470,90000,2.4e6),("WH08","Полтава","Полтавська","Центр",350,80000,1.8e6)]
wh = pd.DataFrame(WH, columns=["warehouse_id","city","oblast","macro_region","distance_from_hub_km","capacity_cases","monthly_fixed_cost_uah"])
wh_dist = wh.set_index("warehouse_id").distance_from_hub_km
OBL = {
 "м. Київ":("WH01",3.0,"Північ",.2,0,"Київ"),"Київська":("WH01",1.8,"Північ",.2,0,"Бровари"),"Чернігівська":("WH01",.9,"Північ",.45,-.5,"Чернігів"),
 "Житомирська":("WH01",1.1,"Північ",.2,-.3,"Житомир"),"Черкаська":("WH04",1.1,"Центр",.15,.3,"Черкаси"),"Сумська":("WH08",.9,"Північ",.6,-.6,"Суми"),
 "Львівська":("WH02",2.4,"Захід",.05,-.3,"Львів"),"Закарпатська":("WH02",1.2,"Захід",.03,1.0,"Ужгород"),"Івано-Франківська":("WH02",1.3,"Захід",.04,-.4,"Івано-Франківськ"),
 "Тернопільська":("WH03",1.0,"Захід",.04,-.4,"Тернопіль"),"Волинська":("WH03",1.0,"Захід",.05,-.5,"Луцьк"),"Рівненська":("WH03",1.1,"Захід",.06,-.4,"Рівне"),
 "Хмельницька":("WH04",1.2,"Захід",.07,-.3,"Хмельницький"),"Чернівецька":("WH02",.9,"Захід",.04,.2,"Чернівці"),
 "Вінницька":("WH04",1.5,"Центр",.1,0,"Вінниця"),"Кіровоградська":("WH04",.9,"Центр",.15,.4,"Кропивницький"),
 "Дніпропетровська":("WH05",3.0,"Схід",.45,.8,"Дніпро"),"Запорізька":("WH05",1.0,"Схід",.75,1.0,"Запоріжжя"),"Донецька":("WH05",.5,"Схід",.9,.9,"Краматорськ"),
 "Одеська":("WH06",2.3,"Південь",.35,1.5,"Одеса"),"Миколаївська":("WH06",.9,"Південь",.55,1.4,"Миколаїв"),"Херсонська":("WH06",.4,"Південь",.85,1.6,"Херсон"),
 "Харківська":("WH07",2.2,"Схід",.75,.2,"Харків"),"Полтавська":("WH08",1.3,"Центр",.25,.3,"Полтава"),
}
obl = pd.DataFrame([(k,*v) for k,v in OBL.items()], columns=["oblast","warehouse_id","pop_mln","macro_region","risk","temp_shift","city"])
obl_i = obl.set_index("oblast")

# ======================= EXTERNAL FACTORS =======================
months = pd.period_range(START, END, freq="M")
base_temp = {1:-3,2:-2,3:3,4:10,5:16,6:20,7:22.5,8:21.5,9:15.5,10:9,11:3,12:-1.5}
ext=[]
for _,o in obl.iterrows():
    for m in months:
        t = base_temp[m.month]+o.temp_shift+rng.normal(0,1.6)+(0.6 if m.year==2024 and m.month in (7,8) else 0)
        out = 0
        if m.year==2024 and m.month in (5,6,7,8): out = rng.uniform(40,110)
        if m.month in (11,12,1,2,3) and not (m.year==2024 and m.month<3): out = rng.uniform(20,90)
        out *= (0.5+o.risk*1.0)
        ext.append((str(m),o.oblast,round(t,1),round(max(out+rng.normal(0,5),0),0)))
ext = pd.DataFrame(ext, columns=["month","oblast","avg_temp_c","power_outage_hours"])
ext_idx = ext.set_index(["month","oblast"])

# ======================= CUSTOMERS =======================
CH_D, CH_MT, CH_TT, CH_HR, CH_PS = "Непрямі дистриб'ютори","Сучасна роздріб (мережі)","Традиційна роздріб","HoReCa","АЗС"
pref = ["Напої","Дистриб'юшн","Трейд","Логістик","Фуд Сервіс","Оптторг","Смак","Базис"]
cust=[]; n=1
for _,o in obl.iterrows():           # distributors
    k = max(1,int(round(o.pop_mln*0.9)))
    for j in range(k):
        base = o.oblast.replace("м. ","").replace("ська","").replace("цька","цьк")
        name = f"ТОВ «{o.city} {pref[(n+j)%len(pref)]}{' '+str(j+1) if j else ''}»"
        tier = rng.choice(["A","B","C"],p=[.25,.45,.30])
        cust.append(dict(customer_id=f"C{n:04d}",customer_name=name,channel=CH_D,tier=tier,oblast=o.oblast,city=o.city,
            size=o.pop_mln/k*{"A":1.4,"B":1.0,"C":.65}[tier]*7.5, p_order=.42,
            credit_limit_uah={"A":2_000_000,"B":900_000,"C":400_000}[tier],
            payment_terms_days=int(rng.choice([14,21,30,45],p=[.2,.35,.35,.1])),cooler=np.nan)); n+=1
mt_names = ["Колос","Добрий Кошик","Ваш Маркет","Смачна Хата","Покупка","Сімейний","Наш Двір","Еко-Лавка","Містечко","Каштан"]
ps_names = ["Мотор","Трасса Плюс","Фаворит Ойл","Дорога","Пальне+","Автошлях"]
hr_kind = ["Ресторан","Кав'ярня","Піцерія","Бар","Готель","Бургерна","Кейтеринг"]
hr_names = ["Липа","Затишок","Під дубом","Гарбуз","Маестро","Сонях","Фабрика","Причал","Вишня","Бульвар","Квартал","Ґанок","Терраса","Мед","Пором"]
tt_kind = ["Магазин","Мінімаркет","Продукти","Гастроном"]
tt_names = ["Оксана","Біля дому","24/7","Лелека","Світанок","Калина","Добробут","Зірка","Ласка","Ранок","Первоцвіт","Вербена"]
weights = obl.pop_mln/obl.pop_mln.sum()
def add(channel,count,mk_name,size_rng,p_order,terms,cooler_p,tier_p):
    global n
    for i in range(count):
        o = obl.iloc[rng.choice(len(obl),p=weights)]
        tier = rng.choice(["A","B","C"],p=tier_p)
        cust.append(dict(customer_id=f"C{n:04d}",customer_name=mk_name(i),channel=channel,tier=tier,oblast=o.oblast,city=o.city,
            size=rng.uniform(*size_rng)*{"A":1.5,"B":1,"C":.6}[tier]*(1+.3*(o.oblast=="м. Київ")),p_order=p_order,
            credit_limit_uah=int(rng.choice(terms[0])),payment_terms_days=int(rng.choice(terms[1])),
            cooler=float(rng.random()<cooler_p))); n+=1
add(CH_MT,30,lambda i:f"Мережа супермаркетів «{mt_names[i%10]}»{' ('+str(i//10+1)+')' if i>=10 else ''}",(1.5,3.5),.22,
    ([1_500_000,3_000_000,5_000_000],[30,45,60]),.85,[.4,.4,.2])
add(CH_PS,25,lambda i:f"АЗС «{ps_names[i%6]}» №{i+1}",(.3,.7),.15,([150_000,300_000],[14,21]),.9,[.3,.5,.2])
add(CH_HR,80,lambda i:f"{hr_kind[i%7]} «{hr_names[i%15]}»{'' if i<15 else ' '+str(i//15+1)}",(.12,.35),.12,
    ([50_000,100_000,200_000],[7,14,21]),.55,[.2,.5,.3])
add(CH_TT,83,lambda i:f"{tt_kind[i%4]} «{tt_names[i%12]}»{'' if i<12 else ' '+str(i//12+1)}",(.12,.4),.10,
    ([30_000,60_000,100_000],[0,7,14]),.45,[.15,.45,.4])
cust = pd.DataFrame(cust)
cust["serving_warehouse"] = cust.oblast.map(obl_i.warehouse_id)
cust["macro_region"] = cust.oblast.map(obl_i.macro_region)
cust["risk"] = cust.oblast.map(obl_i.risk)
cust["contract_start"] = pd.Timestamp("2016-01-01")+pd.to_timedelta(rng.integers(0,2800,len(cust)),unit="D")
cust["contract_end"] = pd.NaT
# new distributor (Lviv, from March 2025)
nd = cust[(cust.channel==CH_D)&(cust.oblast=="Львівська")].index[-1]
cust.loc[nd,"contract_start"] = pd.Timestamp("2025-03-01")
# new customers during period
newi = cust[cust.channel!=CH_D].sample(22,random_state=2).index
cust.loc[newi,"contract_start"] = pd.Timestamp("2024-03-01")+pd.to_timedelta(rng.integers(0,820,22),unit="D")
# churned customers
chi = cust.drop(newi.append(pd.Index([nd]))).sample(18,random_state=3).index
cust.loc[chi,"contract_end"] = pd.Timestamp("2024-08-01")+pd.to_timedelta(rng.integers(0,780,18),unit="D")
# ---- coolers at direct customers: install / removal dates (separate RNG) ----
rng_c = np.random.default_rng(77)
cust["cooler_install_date"] = pd.NaT; cust["cooler_removal_date"] = pd.NaT
has = cust.index[cust.cooler==1]
base_from = cust.loc[has,"contract_start"].clip(lower=pd.Timestamp("2019-01-01"))
cust.loc[has,"cooler_install_date"] = (base_from+pd.to_timedelta(rng_c.integers(0,1500,len(has)),unit="D")).clip(upper=pd.Timestamp("2026-04-30"))
cust.loc[has,"cooler_install_date"] = np.maximum(cust.loc[has,"cooler_install_date"],cust.loc[has,"contract_start"])
newc = cust[(cust.cooler==0)&cust.contract_end.isna()].sample(30,random_state=31).index   # new installs during period
cust.loc[newc,"cooler_install_date"] = np.maximum(pd.Timestamp("2025-01-15")+pd.to_timedelta(rng_c.integers(0,530,30),unit="D"),cust.loc[newc,"contract_start"])
cust.loc[newc,"cooler"] = 1.0
remc = cust[(cust.cooler==1)&cust.contract_end.isna()&(cust.cooler_install_date<"2024-06-01")].sample(6,random_state=32).index
cust.loc[remc,"cooler_removal_date"] = pd.Timestamp("2025-02-01")+pd.to_timedelta(rng_c.integers(0,560,6),unit="D")
cust["n_coolers"] = 0
for ch_,lo,hi in [(CH_MT,3,9),(CH_PS,1,3),(CH_TT,1,2),(CH_HR,1,2)]:
    m_ = (cust.channel==ch_)&(cust.cooler==1); cust.loc[m_,"n_coolers"] = rng_c.integers(lo,hi+1,m_.sum())
cust["cooler_installed"] = np.where(cust.channel==CH_D,"н/д",np.where((cust.cooler==1)&cust.cooler_removal_date.isna(),"Так","Ні"))

# ======================= PROMOS =======================
promo = pd.DataFrame([
 ("PR01","Літо з Coca-Cola","Coca-Cola","2024-06-01","2024-07-31",.08),
 ("PR02","Новорічна вантажівка","Coca-Cola","2024-12-01","2024-12-31",.06),
 ("PR03","Burn — 2+1 у HoReCa","Burn","2025-02-01","2025-03-15",.12),
 ("PR04","Costa Coffee — запуск","Costa Coffee","2025-03-01","2025-04-30",.15),
 ("PR05","Літо з Coca-Cola","Coca-Cola","2025-06-01","2025-07-31",.08),
 ("PR06","Zero Sugar — дегустації","Coca-Cola Zero Sugar","2025-04-01","2025-05-31",.10),
 ("PR07","Fanta — шкільний сезон","Fanta","2025-08-15","2025-09-30",.10),
 ("PR08","Новорічна вантажівка","Coca-Cola","2025-12-01","2025-12-31",.06),
 ("PR09","Monster — запуск у регіонах","Monster","2026-03-01","2026-04-30",.15),
 ("PR10","FuzeTea — літо","FuzeTea","2026-05-15","2026-07-15",.12),
 ("PR11","Літо з Coca-Cola","Coca-Cola","2026-06-01","2026-07-31",.08),
 ("PR12","JD & Coca-Cola — літні тераси","Jack Daniel's & Coca-Cola","2026-06-01","2026-08-31",.10),
],columns=["promo_id","promo_name","brand","start_date","end_date","extra_discount_pct"])
promo[["start_date","end_date"]] = promo[["start_date","end_date"]].apply(pd.to_datetime)

# ======================= PLANT STRIKE SCENARIO =======================
# Real event date: 2026-09-03 (drone attack on the plant in Velyka Dymerka).
# Scale and duration of the stop are NOT public -> modelled scenario (assumption).
STRIKE = pd.Timestamp("2026-09-03")
def plant_factor_day(d, pack):
    if pd.Timestamp("2025-09-01")<=d<=pd.Timestamp("2025-09-21"): return 0.55   # 2025 supply disruption (fictional)
    if d < STRIKE: return 1.0
    if d <= pd.Timestamp("2026-09-09"): return 0.0
    if d <= pd.Timestamp("2026-09-30"): return {"PET":.55,"Glass":.5,"Tetra":.6,"CAN":0.0}[pack]
    if d <= pd.Timestamp("2026-10-19"): return {"PET":.85,"Glass":.8,"Tetra":.9,"CAN":.35}[pack]
    return {"PET":1.0,"Glass":1.0,"Tetra":1.0,"CAN":.9}[pack]
def plant_factor_week(wk, pack):
    return float(np.mean([plant_factor_day(wk+pd.Timedelta(days=i),pack) for i in range(7)]))
# customers lost to competitors after the stop
ev_churn = cust[(cust.channel.isin([CH_TT,CH_HR]))&(cust.contract_end.isna())&(cust.contract_start<"2026-01-01")].sample(5,random_state=21).index
cust.loc[ev_churn,"contract_end"] = pd.Timestamp("2026-09-18")+pd.to_timedelta(rng.integers(0,14,5),unit="D")
cust["churn_reason"] = None
cust.loc[cust.contract_end.notna(),"churn_reason"] = rng.choice(["Перехід до конкурента","Закриття точки","Несплата / борг","Закриття точки (релокація)"],
                                                              cust.contract_end.notna().sum(),p=[.35,.3,.2,.15])
cust.loc[ev_churn,"churn_reason"] = "Перехід до конкурента"

# ======================= ORDERS =======================
ch_disc = {CH_D:.10,CH_MT:.09,CH_HR:.04,CH_TT:.02,CH_PS:.05}
lines_per = {CH_D:10,CH_MT:12,CH_HR:5,CH_TT:5,CH_PS:6}
days = pd.date_range(START,END,freq="D"); days = days[days.weekday<5]
yr_idx = {2024:1.0,2025:1.09,2026:1.09*1.07}; cogs_idx = {2024:1.0,2025:1.07,2026:1.12}
# promo lookup: day -> array of extra discount per sku and promo id per sku
promo_disc = np.zeros((len(days),NP)); promo_id = np.full((len(days),NP),None,dtype=object)
for _,pr in promo.iterrows():
    dm = (days>=pr.start_date)&(days<=pr.end_date); sm = A_brand==pr.brand
    promo_disc[np.ix_(dm,sm)] = pr.extra_discount_pct; promo_id[np.ix_(dm,sm)] = pr.promo_id
temp_lookup = {(m,o):r.avg_temp_c for (m,o),r in ext_idx.iterrows()}
out_lookup = {(m,o):r.power_outage_hours for (m,o),r in ext_idx.iterrows()}
day_month = [str(d.to_period("M")) for d in days]
recs=[]; oid=1
for _,c in cust.iterrows():
    aff = affinity(c.channel)
    act = (days>=c.contract_start)&((days<=c.contract_end) if pd.notna(c.contract_end) else True)
    order_days = np.where(act & (rng.random(len(days))<c.p_order))[0]
    for di in order_days:
        d = days[di]; m = day_month[di]
        t = temp_lookup[(m,c.oblast)]; outh = out_lookup[(m,c.oblast)]
        season = 1+0.03*(t-8)
        if d.month==12 and d.day>10: season*=1.4
        warhit = 1-c.risk*0.35*(1+0.5*np.sin(d.dayofyear/58))
        yrs = (d-START).days/365
        size = c["size"]*season*warhit*(1-outh/900)*rng.lognormal(0,.25)
        if c.cooler==1 and d>=c.cooler_install_date and not (pd.notna(c.cooler_removal_date) and d>=c.cooler_removal_date): size*=1.28
        if pd.Timestamp("2026-09-15")<=d<=pd.Timestamp("2026-10-15") and c.channel in (CH_TT,CH_HR,CH_PS): size*=0.85  # switched to competitors
        if pd.Timestamp("2026-10-01")<=d<=pd.Timestamp("2026-10-23") and c.channel in (CH_D,CH_MT): size*=1.12       # restocking after the stop
        live = A_launch<=np.datetime64(d)
        p = A_w*aff*live; p=p/p.sum()
        k = int(np.clip(rng.poisson(lines_per[c.channel]+2*(c.tier=="A")),2,live.sum()))
        skus = rng.choice(NP,k,replace=False,p=p)
        for s in skus:
            pdisc = promo_disc[di,s]
            disc = round(float(np.clip(ch_disc[c.channel]+pdisc+{"A":.015,"B":0,"C":-.01}[c.tier]+rng.normal(0,.01),0,.3)),3)
            cs = 1.0
            if A_cat[s] in ("Вода","Енергетики","Ізотоніки","Чай","Слабоалкогольні (RTD)"): cs = season**0.6
            if A_cat[s]=="Соки": cs = 1/season**0.5
            if A_cat[s]=="Холодна кава": cs = 1/season**0.2
            mean = size*A_w[s]*25*A_tr[s]**yrs*(1+disc)**2.2*cs*aff[s]**.3
            qty = int(rng.poisson(max(mean,0.3)))+1
            recs.append((oid,di,c.customer_id,s,qty,round(A_price[s]*yr_idx[d.year],2),disc,promo_id[di,s]))
        oid+=1
orders = pd.DataFrame(recs,columns=["oid","di","customer_id","s","cases_ordered","list_price_case_uah","discount_pct","promo_id"])
orders["order_date"] = days[orders.di.values]
orders = orders.sort_values(["order_date","customer_id"]).reset_index(drop=True)
orders["order_id"] = "ORD"+orders.groupby("oid",sort=False).ngroup().add(1).astype(str).str.zfill(6)
orders["sku_id"] = prod.sku_id.values[orders.s]
cmap = cust.set_index("customer_id")
orders["warehouse_id"] = orders.customer_id.map(cmap.serving_warehouse)
orders["channel"] = orders.customer_id.map(cmap.channel)
orders["week"] = orders.order_date.dt.to_period("W-SUN").dt.start_time

# ======================= INVENTORY SIMULATION =======================
dem = orders.groupby(["warehouse_id","sku_id","week"]).cases_ordered.sum().to_dict()
weeks = pd.date_range(orders.week.min(),orders.week.max(),freq="7D")
risk_wh = obl.groupby("warehouse_id").risk.mean()
inv=[]; fill={}
for w_id in wh.warehouse_id:
    for sku,ld,pack in zip(prod.sku_id,prod.launch_date,prod.pack_type):
        stock=None; hist=[]
        for wk in weeks:
            if wk+pd.Timedelta(days=6)<ld: continue
            dmd = dem.get((w_id,sku,wk),0)
            fc = np.mean(hist[-4:]) if hist else dmd
            if stock is None: stock=int(fc*2)
            target = fc*1.25*(1.15 if wk.month in (5,6,11) else 1)
            inbound = max(target+fc*0.85-stock,0)
            if rng.random()<(0.06+risk_wh[w_id]*0.25+(0.08 if wk.month in (12,1,2) else 0)): inbound*=rng.uniform(.2,.7)
            planned=int(round(inbound))
            prod_wk = wk if w_id=="WH01" else wk-pd.Timedelta(days=7)   # regional warehouses get last week's output
            f_ = plant_factor_week(prod_wk, pack)
            inbound = min(inbound*f_, fc*2.2*f_+1) if f_<1 else min(inbound, fc*2.6+5)
            inbound=int(round(inbound*rng.normal(1,.05)))
            avail=stock+inbound; shipped=min(dmd,avail)
            fill[(w_id,sku,wk)] = shipped/dmd if dmd else 1
            closing=avail-shipped
            inv.append((w_id,sku,wk.date(),stock,inbound,dmd,shipped,closing,int(dmd>avail),planned,pack,prod_wk))
            stock=closing; hist.append(dmd)
inv = pd.DataFrame(inv,columns=["warehouse_id","sku_id","week_start","opening_stock_cases","inbound_cases",
                                "demand_cases","shipped_cases","closing_stock_cases","stockout_flag","_planned","_pack","_prod_wk"])
# plant output weekly by line group
po = inv.groupby(["_prod_wk","_pack"],as_index=False)[["inbound_cases","_planned"]].sum()
po = po[(po._prod_wk>=pd.Timestamp("2024-01-01"))&(po._prod_wk<=weeks.max()-pd.Timedelta(days=7))]
cap = po[po._prod_wk<STRIKE].groupby("_pack").inbound_cases.quantile(.9)*1.15
po["capacity_cases"] = po._pack.map(cap).round()
po["factor"] = [plant_factor_week(w,pk) for w,pk in zip(po._prod_wk,po._pack)]
maint = rng.uniform(0,8,len(po)); po["downtime_hours"] = np.round((1-po.factor)*168+np.where(po.factor<1,0,maint),1)
outage_wk = po._prod_wk.dt.month.isin([11,12,1,2]) & (po._prod_wk>=pd.Timestamp("2024-11-01"))
po.loc[outage_wk&(po.factor==1),"downtime_hours"] += np.round(rng.uniform(4,20,(outage_wk&(po.factor==1)).sum()),1)
pre = po._prod_wk<STRIKE-pd.Timedelta(days=7)
po["downtime_reason"] = np.select([(po.factor<1)&pre, po.factor==0, po.factor<1, outage_wk],
    ["Збій постачання сировини та пакування","Атака дрона: зупинка заводу","Відновлювальні роботи після атаки","Відключення електроенергії + планове ТО"],"Планове ТО")
plant = po.rename(columns={"_prod_wk":"week_start","_pack":"line_group","inbound_cases":"actual_output_cases","_planned":"planned_output_cases"})[
    ["week_start","line_group","capacity_cases","planned_output_cases","actual_output_cases","downtime_hours","downtime_reason"]]
plant["week_start"]=plant.week_start.dt.date
inv = inv.drop(columns=["_planned","_pack","_prod_wk"])
orders["fill"] = [fill.get(k,1) for k in zip(orders.warehouse_id,orders.sku_id,orders.week)]
orders["cases_delivered"] = np.floor(orders.cases_ordered*orders.fill).astype(int)

# cancellations (whole order)
canc_orders = orders.order_id.drop_duplicates().sample(frac=.006,random_state=12)
canc = orders.order_id.isin(canc_orders)
orders.loc[canc,"cases_delivered"]=0

# ======================= DELIVERY & ECONOMICS =======================
crisk = orders.customer_id.map(cmap.risk).values
lead = np.where(orders.warehouse_id=="WH01",1,2)+np.where(orders.channel.isin([CH_HR,CH_TT]),1,0)
orders["requested_delivery_date"] = orders.order_date+pd.to_timedelta(lead,unit="D")
# delay per order (same for all lines)
ou = orders.drop_duplicates("order_id")[["order_id","order_date","customer_id"]].copy()
r = ou.customer_id.map(cmap.risk).values
winter = ou.order_date.dt.month.isin([12,1,2]).values
od = ou.order_date
p_late = .05+r*.25+winter*.06+np.where((od>=STRIKE)&(od<=pd.Timestamp("2026-09-30")),.30,0)+np.where((od>pd.Timestamp("2026-09-30"))&(od<=pd.Timestamp("2026-10-15")),.10,0)
late = rng.random(len(ou))<p_late
ou["delay"] = np.where(late,rng.choice([1,1,1,2,2,3,5],len(ou)),0)
orders = orders.merge(ou[["order_id","delay"]],on="order_id")
orders["actual_delivery_date"] = orders.requested_delivery_date+pd.to_timedelta(orders.delay,unit="D")
full = orders.cases_delivered==orders.cases_ordered; ontime = orders.delay==0
orders["delivery_status"] = np.select([orders.order_id.isin(canc_orders),
                                        full&ontime, full&~ontime, ~full&ontime],
                                       ["Скасовано","Вчасно і повністю","Із запізненням","Неповна поставка"],
                                       "Із запізненням і неповна")
orders.loc[orders.delivery_status=="Скасовано","actual_delivery_date"]=pd.NaT

prod_i = prod.set_index("sku_id")
units = orders.sku_id.map(prod_i.units_per_case); vol = orders.sku_id.map(prod_i.volume_l)
orders["volume_liters"] = (orders.cases_delivered*units*vol).round(2)
orders["gross_revenue_uah"] = (orders.cases_delivered*orders.list_price_case_uah).round(2)
orders["net_revenue_uah"] = (orders.gross_revenue_uah*(1-orders.discount_pct)).round(2)
cidx = orders.order_date.dt.year.map(cogs_idx)
orders["cogs_uah"] = (orders.cases_delivered*orders.sku_id.map(prod_i.cogs_case_2024_uah)*cidx).round(2)
# logistics: hub->warehouse trunk per case by distance + last-mile per case by channel (+ risk, fuel inflation)
trunk = 6+orders.warehouse_id.map(wh_dist)*0.035
last_mile = orders.channel.map({CH_D:4,CH_MT:6,CH_HR:16,CH_TT:13,CH_PS:11})
fuel = orders.order_date.dt.year.map({2024:1,2025:1.08,2026:1.15})
orders["logistics_cost_uah"] = (orders.cases_delivered*(trunk+last_mile)*(1+crisk*.4)*fuel*rng.normal(1,.06,len(orders))).round(2)
orders["gross_profit_uah"] = (orders.net_revenue_uah-orders.cogs_uah-orders.logistics_cost_uah).round(2)
orders["promo_flag"] = orders.promo_id.notna().astype(int)

cols = ["order_id","order_date","customer_id","warehouse_id","sku_id","channel","cases_ordered","cases_delivered",
        "volume_liters","list_price_case_uah","discount_pct","promo_flag","promo_id","gross_revenue_uah","net_revenue_uah",
        "cogs_uah","logistics_cost_uah","gross_profit_uah","requested_delivery_date","actual_delivery_date","delivery_status"]
orders = orders[cols]

# ======================= COOLERS =======================
MODELS = {  # model: doors, capacity_l, purchase cost 2024, monthly base service, kWh/month, base cases/month at reference outlet
 "Настільний 100 л":(1,100,14000,180,35,9),"Однодверний 400 л":(1,400,32000,300,95,26),
 "Дводверний 800 л":(2,800,58000,450,160,50),"Відкрита гірка 600 л":(0,600,95000,650,320,85)}
eligible = prod.sku_id[prod.pack_type.isin(["PET","CAN","Glass"])&(prod.volume_l<=1.0)]
oe = orders[orders.sku_id.isin(eligible)&(orders.delivery_status!="Скасовано")].copy()
oe["month"] = oe.order_date.dt.to_period("M")
cust_m = oe.groupby(["customer_id","month"])[["cases_delivered","volume_liters","net_revenue_uah","gross_profit_uah"]].sum()
oe["wh"] = oe.warehouse_id
dist_m = oe[oe.channel==CH_D].groupby(["wh","month"])[["cases_delivered","volume_liters","net_revenue_uah","gross_profit_uah"]].sum()
dist_m = dist_m.div(dist_m.cases_delivered,axis=0)   # per-case economics for distributor-served coolers
infl = {2018:.8,2019:.83,2020:.85,2021:.9,2022:.95,2023:.97,2024:1,2025:1.08,2026:1.14}
def model_for(ot):
    pr = {"Мінімаркет":[.05,.45,.35,.15],"Сучасна роздріб (мережі)":[0,.2,.4,.4],"АЗС":[.1,.5,.4,0],"HoReCa":[.3,.55,.15,0],
          "Кіоск":[.45,.55,0,0],"Магазин біля дому":[.15,.65,.2,0],"Традиційна роздріб":[.15,.65,.2,0]}[ot]
    return rng_c.choice(list(MODELS),p=pr)
creg=[]; k=1
# (a) coolers at direct customers
for _,c in cust[cust.cooler==1].iterrows():
    end_ = c.cooler_removal_date if pd.notna(c.cooler_removal_date) else c.contract_end
    reason = "Низькі продажі" if pd.notna(c.cooler_removal_date) else (("Закриття точки" if "Закриття" in str(c.churn_reason) else "Клієнт припинив співпрацю") if pd.notna(c.contract_end) else None)
    for j in range(int(c.n_coolers)):
        mdl = model_for(c.channel)
        creg.append(dict(cooler_id=f"CL{k:05d}",placement="Прямий клієнт",customer_id=c.customer_id,outlet_type=c.channel,
            oblast=c.oblast,macro_region=c.macro_region,warehouse_id=c.serving_warehouse,model=mdl,install_date=c.cooler_install_date,
            removal_date=end_,removal_reason=reason,_n=int(c.n_coolers))); k+=1
# (b) coolers at outlets served by distributors
dd = cust[cust.channel==CH_D]
wts = (dd["size"]/dd["size"].sum()).values
for i in range(1300):
    c = dd.iloc[rng_c.choice(len(dd),p=wts)]
    ot = rng_c.choice(["Кіоск","Магазин біля дому","Мінімаркет","АЗС","HoReCa"],p=[.15,.45,.2,.08,.12])
    inst = pd.Timestamp("2018-01-01")+pd.Timedelta(days=int(rng_c.integers(0,2190))) if rng_c.random()<.72 else pd.Timestamp("2024-01-01")+pd.Timedelta(days=int(rng_c.integers(0,1000)))
    inst = max(inst, pd.Timestamp(c.contract_start))
    rem, reason = pd.NaT, None
    if pd.notna(c.contract_end): rem, reason = c.contract_end, "Дистриб'ютор припинив співпрацю"
    elif rng_c.random()<.09:
        rem = max(inst,pd.Timestamp("2024-01-01"))+pd.Timedelta(days=int(rng_c.integers(30,1000)))
        reason = rng_c.choice(["Пошкоджено внаслідок обстрілу","Закриття точки","Низькі продажі","Перехід точки до конкурента"],
                              p=np.array([.1+c.risk*.6,.35,.3,.25])/(1+c.risk*.6))
        if rem>END: rem, reason = pd.NaT, None
    creg.append(dict(cooler_id=f"CL{k:05d}",placement="Точка дистриб'ютора",customer_id=c.customer_id,outlet_type=ot,
        oblast=c.oblast,macro_region=c.macro_region,warehouse_id=c.serving_warehouse,model=model_for(ot),install_date=inst,
        removal_date=rem,removal_reason=reason,_n=1)); k+=1
creg = pd.DataFrame(creg)
creg["doors"] = creg.model.map(lambda m: MODELS[m][0]); creg["capacity_l"] = creg.model.map(lambda m: MODELS[m][1])
creg["purchase_cost_uah"] = (creg.model.map(lambda m: MODELS[m][2])*creg.install_date.dt.year.map(infl)*rng_c.normal(1,.04,len(creg))).round(0)
creg["install_cost_uah"] = (2500+creg.warehouse_id.map(wh_dist)*4+rng_c.normal(0,300,len(creg))).round(0)
creg["electricity_kwh_month"] = creg.model.map(lambda m: MODELS[m][4])
creg["depreciation_years"] = 7
# monthly performance
cm=[]
risk_o = obl_i.risk
for _,r in creg.iterrows():
    first = max(r.install_date,START).to_period("M"); last = (min(r.removal_date,END) if pd.notna(r.removal_date) else END).to_period("M")
    if first>last: continue
    mdl = MODELS[r.model]; rk = risk_o[r.oblast]
    otf = {"Кіоск":.8,"Магазин біля дому":1,"Мінімаркет":1.3,"АЗС":1.2,"HoReCa":.9}.get(r.outlet_type,1)
    qual = rng_c.lognormal(0,.3)           # persistent location quality
    for m in pd.period_range(first,last,freq="M"):
        dim = m.days_in_month
        a0 = max(r.install_date, m.start_time); a1 = min(r.removal_date if pd.notna(r.removal_date) else END, m.end_time)
        active = max((a1.normalize()-a0.normalize()).days+1,0)
        if active==0: continue
        t = temp_lookup[(str(m),r.oblast)]; outh = out_lookup[(str(m),r.oblast)]
        brk = rng_c.random()<.03
        down = min(round(outh/24*.6+(rng_c.integers(2,11) if brk else 0),1),active)
        purity = np.clip(rng_c.normal(.86-rk*.12,.06),.4,1)
        if str(m)=="2026-09": purity*= .72
        if str(m)=="2026-10": purity*= .86
        if str(m)=="2025-09": purity*= .93
        plano = np.clip(purity-rng_c.normal(.05,.05),.3,1)
        uptime = 1-down/active*.8
        if r.placement=="Прямий клієнт":
            key=(r.customer_id,m)
            if key not in cust_m.index: continue
            cv = cust_m.loc[key]
            share = {CH_TT:.55,CH_PS:.6,CH_HR:.5,CH_MT:.18}[r.outlet_type]
            f_ = share/r._n*uptime*(purity/.86)**.5*rng_c.normal(1,.08)
            cases = max(cv.cases_delivered*f_,0); lit=cv.volume_liters*f_; rev=cv.net_revenue_uah*f_; gp=cv.gross_profit_uah*f_
        else:
            season = max(1+0.045*(t-8),.35)
            strike = {"2026-09":.65,"2026-10":.85,"2025-09":.92}.get(str(m),1)
            cases = mdl[5]*otf*qual*season*(1-rk*.3)*uptime*(purity/.86)*strike*active/dim*rng_c.lognormal(0,.15)
            pc = dist_m.loc[(r.warehouse_id,m)] if (r.warehouse_id,m) in dist_m.index else dist_m.xs(r.warehouse_id).iloc[-1]
            lit=cases*pc.volume_liters; rev=cases*pc.net_revenue_uah; gp=cases*pc.gross_profit_uah
        svc = mdl[3]*active/dim*{2024:1,2025:1.08,2026:1.15}[m.year] + (rng_c.uniform(1500,6000) if brk else 0)
        cm.append((r.cooler_id,str(m),active,down,round(purity*100,1),round(plano*100,1),round(cases,1),round(lit,1),
                   round(rev,2),round(gp,2),round(svc,2),int(brk)))
cool_m = pd.DataFrame(cm,columns=["cooler_id","month","active_days","downtime_days","purity_pct","planogram_compliance_pct",
    "cooler_sales_cases","cooler_sales_liters","cooler_net_revenue_uah","cooler_gross_profit_uah","service_cost_uah","breakdown_flag"])
creg = creg.drop(columns=["_n"])
for c_ in ["install_date","removal_date"]: creg[c_]=pd.to_datetime(creg[c_]).dt.date
print("coolers",len(creg),"cooler-months",len(cool_m))

# ======================= SALES PLAN =======================
o2 = orders.merge(prod[["sku_id","category"]],on="sku_id"); o2["month"]=o2.order_date.dt.to_period("M")
fact = o2.groupby(["customer_id","category","month"]).cases_ordered.sum()
plan=[]
for (cid,cat,m),v in fact.items():
    base = fact.get((cid,cat,m-12),np.nan)
    if np.isnan(base): base = v*rng.normal(1,.12)
    plan.append((str(m),cid,cat,int(round(base*rng.normal(1.08,.06)))))
plan = pd.DataFrame(plan,columns=["month","customer_id","category","plan_cases"])

# ======================= A/B TEST 1: promo 10+1 (outlets) =======================
N=4000
ab = pd.DataFrame({"outlet_id":[f"OUT{i:05d}" for i in range(1,N+1)],
                   "oblast":rng.choice(obl.oblast,N,p=weights),
                   "outlet_type":rng.choice(["Кіоск","Магазин біля дому","Мінімаркет","АЗС"],N,p=[.2,.45,.25,.1]),
                   "group":rng.choice(["control","treatment"],N)})
ab["cases_pre_4w"] = np.round(rng.gamma(2.2,5.5,N)*ab.outlet_type.map({"Кіоск":.6,"Магазин біля дому":1,"Мінімаркет":1.6,"АЗС":1.2}),1)
ab["cases_test_4w"] = np.round(ab.cases_pre_4w*rng.normal(1.02,.25,N)*np.where(ab.group=="treatment",1.07,1),1).clip(0)
ab["reordered_within_14d"] = (rng.random(N)<np.where(ab.group=="treatment",.47,.42)).astype(int)
ab["promo_cost_uah"] = np.where(ab.group=="treatment",np.round(ab.cases_test_4w*28,0),0)

# ======================= A/B TEST 2: B2B app + bundle vs sales rep =======================
M=1400
ab2 = pd.DataFrame({"outlet_id":[f"B2B{i:05d}" for i in range(1,M+1)],
                    "segment":rng.choice([CH_TT,CH_HR],M,p=[.62,.38]),
                    "oblast":rng.choice(obl.oblast,M,p=weights)})
ab2["macro_region"]=ab2.oblast.map(obl_i.macro_region)
ab2["cooler_installed"]=np.where(rng.random(M)<np.where(ab2.segment==CH_HR,.55,.45),"Так","Ні")
ab2["group"]=rng.choice(["Control","Treatment"],M)
ab2["order_channel"]=np.where(ab2.group=="Treatment","B2B-застосунок + бандл-промо","Торговий представник")
base_f = np.where(ab2.segment==CH_HR,6.5,5.0)*np.where(ab2.cooler_installed=="Так",1.25,1)
ab2["pre_period_orders_60d"]=rng.poisson(base_f)
ab2["test_period_orders_60d"]=rng.poisson(base_f*np.where(ab2.group=="Treatment",1.12,1.0)*rng.lognormal(0,.2,M))
aov = rng.lognormal(np.log(np.where(ab2.segment==CH_HR,6200,4300)),.45)*np.where(ab2.cooler_installed=="Так",1.3,1)
ab2["avg_order_value_uah"]=np.round(aov*np.where(ab2.group=="Treatment",1.035,1.0),0)   # small, likely not significant
ab2["volume_liters_60d"]=np.round(ab2.test_period_orders_60d*ab2.avg_order_value_uah/38*rng.normal(1,.1,M),1).clip(0)
ab2["reordered_within_30d"]=(rng.random(M)<np.where(ab2.group=="Treatment",.71,.63)).astype(int)
ab2["app_active_days"]=np.where(ab2.group=="Treatment",rng.integers(3,40,M),0)

# ======================= DIRTY RAW COPY =======================
raw = orders.copy()
for c_ in ["order_date","requested_delivery_date","actual_delivery_date"]: raw[c_]=pd.to_datetime(raw[c_]).dt.strftime("%Y-%m-%d")
raw = pd.concat([raw,raw.sample(frac=.004,random_state=3)])
raw = raw.reset_index(drop=True)
def pick(fr,seed): return raw.sample(frac=fr,random_state=seed).index
raw.loc[pick(.01,4),"discount_pct"]=np.nan
raw.loc[pick(.003,5),"net_revenue_uah"]=np.nan
i=pick(.002,6); raw.loc[i,"cases_ordered"]*=-1
i=pick(.0005,7); raw.loc[i,"cases_ordered"]*=100
i=pick(.01,8); raw.loc[i,"channel"]=raw.loc[i,"channel"].map({CH_TT:"традиційна роздріб ",CH_MT:"Мережі",CH_HR:"Horeca",
                                                               CH_D:"дистриб'ютори",CH_PS:"азс"})
i=pick(.005,9); raw.loc[i,"sku_id"]=raw.loc[i,"sku_id"].str.lower()+" "
i=pick(.003,10); raw.loc[i,"delivery_status"]=np.nan
i=pick(.002,13); raw.loc[i,"logistics_cost_uah"]=np.nan
raw = raw.sample(frac=1,random_state=11).reset_index(drop=True)

# ======================= SAVE =======================
os.makedirs(OUT,exist_ok=True)
prod.drop(columns=["_w","rp"]).assign(launch_date=prod.launch_date.dt.date).to_csv(f"{OUT}/products.csv",index=False)
wh.to_csv(f"{OUT}/warehouses.csv",index=False)
cust[["customer_id","customer_name","channel","tier","city","oblast","macro_region","serving_warehouse","cooler_installed",
      "credit_limit_uah","payment_terms_days","contract_start","contract_end","churn_reason"]].assign(
      contract_start=cust.contract_start.dt.date,contract_end=cust.contract_end.dt.date).to_csv(f"{OUT}/customers.csv",index=False)
promo.assign(start_date=promo.start_date.dt.date,end_date=promo.end_date.dt.date).to_csv(f"{OUT}/promos.csv",index=False)
raw.to_csv(f"{OUT}/orders_raw.csv",index=False)
inv.to_csv(f"{OUT}/inventory_weekly.csv",index=False)
plan.to_csv(f"{OUT}/sales_plan_monthly.csv",index=False)
ext.to_csv(f"{OUT}/external_factors_monthly.csv",index=False)
ab.to_csv(f"{OUT}/ab_test_promo_10plus1.csv",index=False)
ab2.to_csv(f"{OUT}/ab_test_b2b_app.csv",index=False)
plant.to_csv(f"{OUT}/plant_output_weekly.csv",index=False)
creg.to_csv(f"{OUT}/coolers.csv",index=False)
cool_m.to_csv(f"{OUT}/cooler_performance_monthly.csv",index=False)
events = pd.DataFrame([
 ("E01","2024-05-15","2024-08-31","Енергетика","Дефіцит електроенергії влітку 2024: графіки відключень","Реальне явище; вплив на продажі змодельовано"),
 ("E02","2024-11-01","2025-03-31","Енергетика","Зимові відключення світла 2024/25","Реальне явище; вплив змодельовано"),
 ("E03","2025-11-01","2026-03-31","Енергетика","Зимові відключення світла 2025/26","Реальне явище; вплив змодельовано"),
 ("E04a","2025-09-01","2025-09-21","Збій постачання","Збій постачання сировини та пакування: завод працює на ~55% потужності","Вигадана подія"),
 ("E04","2026-09-03","2026-09-09","Атака на завод","Удар дрона по заводу у Великій Димерці: повна зупинка виробництва","Дата реальна; тривалість і масштаб — сценарне припущення"),
 ("E05","2026-09-10","2026-09-30","Відновлення","Робота на зниженій потужності (PET ~55%, Glass ~50%, Tetra ~60%), лінія CAN не працює","Сценарне припущення"),
 ("E06","2026-10-01","2026-10-19","Відновлення","Поступове відновлення (PET ~85%, CAN ~35%)","Сценарне припущення"),
 ("E07","2026-10-20",None,"Відновлення","Вихід на штатну потужність (CAN ~90%)","Сценарне припущення"),
],columns=["event_id","start_date","end_date","event_type","description","data_note"])
events.to_csv(f"{OUT}/events.csv",index=False)
summ = orders.merge(prod[["sku_id","brand","category"]],on="sku_id").merge(cust[["customer_id","macro_region"]],on="customer_id")
summ["month"]=summ.order_date.dt.to_period("M").astype(str)
summ = summ.groupby(["month","macro_region","channel","category","brand"],as_index=False)[
    ["cases_ordered","cases_delivered","volume_liters","gross_revenue_uah","net_revenue_uah","cogs_uah","logistics_cost_uah","gross_profit_uah"]].sum().round(2)
summ.to_csv(f"{OUT}/orders_monthly_summary.csv",index=False)
print("summary rows",len(summ))
print("orders",len(orders),"raw",len(raw),"cust",len(cust),"inv",len(inv),"plan",len(plan))
g = orders.groupby(orders.order_date.dt.year)[["net_revenue_uah","gross_profit_uah"]].sum()/1e9; print(g.round(2))
print(orders.groupby("channel")[["net_revenue_uah","gross_profit_uah","logistics_cost_uah"]].sum().assign(
      gm=lambda x:(x.gross_profit_uah/x.net_revenue_uah).round(3)))
print(orders.delivery_status.value_counts(normalize=True).round(3))
print("fill", round(orders.cases_delivered.sum()/orders.cases_ordered.sum(),3))
