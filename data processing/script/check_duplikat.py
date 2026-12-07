import pandas as pd
from pathlib import Path

BASE = Path(__file__).parent
FCOMB = BASE / "raw" / "combined.csv"
REPORTS = BASE / "reports"

# --- Pass 1: simpan AWB + hash isi baris + nomor baris ---
parts, offset = [], 0
for chunk in pd.read_csv(FCOMB, dtype=str, chunksize=200_000):
    h = pd.util.hash_pandas_object(chunk, index=False)
    parts.append(pd.DataFrame({
        "AWB": chunk["AWB"].values,
        "h": h.values,
        "row": range(offset, offset + len(chunk)),
    }))
    offset += len(chunk)
df = pd.concat(parts, ignore_index=True)

# --- Ringkasan per AWB ---
g = df.groupby("AWB").agg(n=("h", "size"), versi=("h", "nunique"))
dup = g[g["n"] > 1]

print("Total baris                    :", len(df))
print("AWB unik                       :", len(g))
print("AWB yang muncul >1x            :", len(dup))
print("\nDistribusi jumlah kemunculan:")
print(dup["n"].value_counts().sort_index())
print("\nAWB duplikat IDENTIK (1 versi) :", (dup["versi"] == 1).sum())
print("AWB duplikat KONFLIK (>1 versi):", (dup["versi"] > 1).sum())

# --- Posisi kemunculan ulang di dalam file ---
repeat_rows = df.loc[df.duplicated("AWB", keep="first"), "row"]
print("\nBaris kemunculan ulang: pertama =", repeat_rows.min(),
      "| terakhir =", repeat_rows.max(), "| jumlah =", len(repeat_rows))

# --- Pass 2: simpan contoh AWB konflik untuk dilihat langsung ---
conf_awb = set(dup[dup["versi"] > 1].index[:20])
if conf_awb:
    sample = []
    for chunk in pd.read_csv(FCOMB, dtype=str, chunksize=200_000):
        sample.append(chunk[chunk["AWB"].isin(conf_awb)])
    out = pd.concat(sample).sort_values("AWB", kind="stable")
    out.to_csv(REPORTS / "sample_konflik.csv", index=False)
    print("\nContoh konflik disimpan ke reports\\sample_konflik.csv")