import sys
import re
from collections import Counter
import pandas as pd
from pathlib import Path

BASE = Path(__file__).parent
NAME = sys.argv[1] if len(sys.argv) > 1 else "logistics_dataset_100k.csv"
FP = BASE / ("clean" if NAME.endswith("_clean.csv") else "raw") / NAME
OUT = BASE / "reports" / f"profiling_{Path(NAME).stem}.txt"

CAT = ["Shipper", "Customer_Platform", "Payment_Method", "Origin_Branch",
       "Destination_Branch", "Pickup_Status", "Delivery_Status"]
ADDR = ["Shipper_Address", "Destination_Address"]
DATES = ["Requested_Pickup_Date", "Actual_Pickup_Date"]
TIMES = ["Inbound_Origin_Time", "Outbound_Origin_Time",
         "Inbound_Dest_Time", "Outbound_Dest_Time"]

nulls, padded, maxlen = Counter(), Counter(), Counter()
cat = {c: Counter() for c in CAT}
addr_set = {c: set() for c in ADDR}
dt_min, dt_max, dt_bad = {}, {}, Counter()
delay_vals, delay_bad, delay_nonint = Counter(), 0, 0
anom = Counter()
status_vs_actual = Counter()
rows = 0

# na_values=[""] -> hanya sel kosong yang dianggap NULL.
# Teks seperti "NA"/"None" TIDAK diubah diam-diam (sesuai PRD 2.4).
reader = pd.read_csv(FP, dtype=str, chunksize=200_000,
                     keep_default_na=False, na_values=[""])
for ch in reader:
    rows += len(ch)

    for c in ch.columns:
        s = ch[c]
        nulls[c] += s.isna().sum()
        nn = s.dropna()
        padded[c] += (nn != nn.str.strip()).sum()
        if len(nn):
            maxlen[c] = max(maxlen[c], nn.str.len().max())

    for c in CAT:
        cat[c].update(ch[c].dropna())
    for c in ADDR:
        addr_set[c].update(ch[c].dropna())

    anom["AWB tidak sesuai pola AWB+7 digit"] += (
        ~ch["AWB"].fillna("").str.fullmatch(r"AWB\d{7}")).sum()

    p = {}
    for c in DATES + TIMES:
        p[c] = pd.to_datetime(ch[c], errors="coerce", format="ISO8601")
        dt_bad[c] += (ch[c].notna() & p[c].isna()).sum()
        lo, hi = p[c].min(), p[c].max()
        if not pd.isna(lo):
            dt_min[c] = min(dt_min.get(c, lo), lo)
            dt_max[c] = max(dt_max.get(c, hi), hi)

    d = pd.to_numeric(ch["Pickup_Delay_Days"], errors="coerce")
    delay_bad += (ch["Pickup_Delay_Days"].notna() & d.isna()).sum()
    delay_nonint += (d.notna() & (d % 1 != 0)).sum()
    delay_vals.update(d.dropna().astype(float))

    req, act = p["Requested_Pickup_Date"], p["Actual_Pickup_Date"]
    both = req.notna() & act.notna() & d.notna()
    anom["Delay != selisih (Actual - Requested)"] += (
        (act - req).dt.days[both] != d[both]).sum()
    anom["Actual_Pickup < Requested_Pickup"] += (act < req).sum()
    anom["Delay terisi tapi Actual_Pickup NULL"] += (d.notna() & act.isna()).sum()
    anom["Actual_Pickup terisi tapi Delay NULL"] += (act.notna() & d.isna()).sum()
    anom["Origin_Branch == Destination_Branch"] += (
        ch["Origin_Branch"] == ch["Destination_Branch"]).sum()

    for a, b in [("Inbound_Origin_Time", "Outbound_Origin_Time"),
                 ("Outbound_Origin_Time", "Inbound_Dest_Time"),
                 ("Inbound_Dest_Time", "Outbound_Dest_Time")]:
        anom[f"Urutan salah: {a} > {b}"] += (
            p[a].notna() & p[b].notna() & (p[a] > p[b])).sum()

    status_vs_actual.update(zip(ch["Pickup_Status"].fillna("<NULL>"),
                                act.isna()))

# ---------------- Laporan ----------------
L = []
def w(x=""): L.append(str(x))

w(f"PROFILING: {NAME}")
w(f"Baris: {rows:,} | Kolom: {len(nulls)}")
w("\n== NULL, spasi berlebih, panjang maksimum per kolom ==")
w(f"{'Kolom':26s}{'NULL':>12s}{'Spasi pinggir':>15s}{'Maks panjang':>14s}")
for c in nulls:
    w(f"{c:26s}{nulls[c]:>12,}{padded[c]:>15,}{maxlen[c]:>14}")

w("\n== Kolom kategorikal: jumlah nilai unik & distribusi ==")
for c in CAT:
    w(f"\n{c}: {len(cat[c])} nilai unik")
    for k, v in cat[c].most_common(40):
        w(f"   {k!r:35s}{v:>12,}")
for c in ADDR:
    w(f"\n{c}: {len(addr_set[c]):,} alamat unik")

w("\n== Rentang tanggal/waktu ==")
for c in DATES + TIMES:
    w(f"{c:26s}{str(dt_min.get(c)):>30s} s/d {str(dt_max.get(c))}"
      f"   | tidak bisa di-parse: {dt_bad[c]:,}")

w("\n== Pickup_Delay_Days ==")
w(f"Non-numerik: {delay_bad:,} | Nilai pecahan (bukan bulat): {delay_nonint:,}")
for k in sorted(delay_vals):
    w(f"   {k:>8}  {delay_vals[k]:>12,}")

w("\n== Pickup_Status vs Actual_Pickup_Date NULL? ==")
for (s, isnull), n in sorted(status_vs_actual.items()):
    w(f"   {s:15s} Actual NULL={isnull!s:6s}{n:>12,}")

w("\n== Anomali (DICATAT, tidak diperbaiki) ==")
for k, v in anom.items():
    w(f"   {k:48s}{v:>12,}")

text = "\n".join(L)
print(text)
OUT.write_text(text, encoding="utf-8")
print(f"\nTersimpan: {OUT}")