import pandas as pd
from pathlib import Path

RAW = Path(__file__).parent / "raw"
F100K = RAW / "logistics_dataset_100k.csv"
FCOMB = RAW / "combined.csv"

# --- A. File 100k: baca penuh (kecil), semua sebagai teks ---
df100 = pd.read_csv(F100K, dtype=str)
print("100k: baris =", len(df100), "| AWB unik =", df100["AWB"].nunique(),
      "| AWB kosong =", df100["AWB"].isna().sum())

# --- B. combined.csv: baca hanya kolom AWB (hemat memori) ---
awb_comb = pd.read_csv(FCOMB, dtype=str, usecols=["AWB"])["AWB"]
print("combined: baris =", len(awb_comb), "| AWB unik =", awb_comb.nunique(),
      "| AWB kosong =", awb_comb.isna().sum())
print("combined: baris dengan AWB duplikat =", awb_comb.duplicated(keep=False).sum())

# --- C. Tumpang tindih AWB ---
set100 = set(df100["AWB"])
set_comb = set(awb_comb.dropna())
print("AWB 100k yang ada di combined :", len(set100 & set_comb))
print("AWB 100k yang TIDAK ada di combined :", len(set100 - set_comb))

# --- D. Apakah 100k = 100.000 baris pertama combined? ---
head = pd.read_csv(FCOMB, dtype=str, nrows=100_000)
print("100k identik dengan 100.000 baris pertama combined :",
      df100.equals(head))