import pandas as pd
from pathlib import Path

BASE = Path(__file__).parent
SRC = BASE / "clean" / "combined_clean.csv"
OUT = BASE / "clean" / "sample_1000.csv"

# Ambil 100.000 baris pertama, lalu sampel acak 1000 (seed tetap -> bisa diulang)
df = pd.read_csv(SRC, dtype=str, keep_default_na=False, na_values=[""], nrows=100_000)
s = df.sample(n=1000, random_state=42).sort_values("source_row", key=lambda x: x.astype(int))
s.to_csv(OUT, index=False)
print("Sampel:", len(s), "baris ->", OUT)
print(s["Delivery_Status"].eq("N/A").sum(), "baris N/A |",
      s["Inbound_Origin_Time"].isna().sum(), "baris tanpa milestone")