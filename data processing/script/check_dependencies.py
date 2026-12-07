import pandas as pd
from pathlib import Path

BASE = Path(__file__).parent
FP = BASE / "raw" / "combined.csv"
OUT = BASE / "reports" / "dependencies_combined.txt"

USE = ["AWB", "Shipper", "Shipper_Address", "Customer_Platform",
       "Origin_Branch", "Destination_Branch", "Destination_Address",
       "Pickup_Status", "Delivery_Status",
       "Inbound_Origin_Time", "Outbound_Origin_Time",
       "Inbound_Dest_Time", "Outbound_Dest_Time"]
TIMES = USE[-4:]

parts = []
for ch in pd.read_csv(FP, dtype=str, usecols=USE, chunksize=200_000,
                      keep_default_na=False, na_values=[""]):
    for t in TIMES:
        ch[t] = ch[t].notna().astype("int8")   # simpan hanya ada/tidak
    parts.append(ch)
df = pd.concat(parts, ignore_index=True)

n_raw = len(df)
df = df.drop_duplicates(subset="AWB", keep="first")   # hanya di memori
L = []
def w(x=""): L.append(str(x))

w(f"Baris mentah: {n_raw:,} | setelah dedup AWB: {len(df):,}")

def fd(det, dep):
    """Berapa nilai 'dep' berbeda untuk tiap nilai 'det'?"""
    k = df.groupby(det)[dep].nunique()
    w(f"\n{det} -> {dep}")
    w(f"   jumlah {det}: {len(k)} | maks nilai {dep} per {det}: {k.max()}"
      f" | min: {k.min()}")
    w(f"   Berlaku (tiap {det} hanya 1 {dep})? {bool((k == 1).all())}")

fd("Shipper", "Shipper_Address")
fd("Shipper_Address", "Shipper")
fd("Shipper_Address", "Origin_Branch")
fd("Destination_Address", "Destination_Branch")
fd("Shipper", "Customer_Platform")

w("\n== Pola ketersediaan 4 milestone (1=ada, 0=NULL) x Delivery_Status N/A? ==")
df["pola"] = (df["Inbound_Origin_Time"].astype(str) + df["Outbound_Origin_Time"].astype(str)
              + df["Inbound_Dest_Time"].astype(str) + df["Outbound_Dest_Time"].astype(str))
df["status_NA"] = df["Delivery_Status"].eq("N/A")
w(pd.crosstab(df["pola"], df["status_NA"]).to_string())

w("\n== Pola milestone x Pickup_Status ==")
w(pd.crosstab(df["pola"], df["Pickup_Status"]).to_string())

w("\n== Contoh 10 alamat shipper & kota (setelah koma terakhir) ==")
sa = df["Shipper_Address"].drop_duplicates().head(10)
for a in sa: w("   " + a)

text = "\n".join(L)
print(text)
OUT.write_text(text, encoding="utf-8")