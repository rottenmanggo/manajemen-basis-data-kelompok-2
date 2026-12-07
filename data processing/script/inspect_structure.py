import pandas as pd
from pathlib import Path

RAW = Path(__file__).parent / "raw"
FILES = ["logistics_dataset_100k.csv", "combined.csv"]

info = {}

for name in FILES:
    fp = RAW / name

    # 1) Header saja (nrows=0 -> tidak membaca isi data)
    cols = list(pd.read_csv(fp, nrows=0).columns)

    # 2) Hitung baris per chunk, hanya kolom pertama, supaya hemat memori
    total = 0
    for chunk in pd.read_csv(fp, dtype=str, usecols=[0], chunksize=200_000):
        total += len(chunk)

    info[name] = {"cols": cols, "rows": total}

    print("=" * 60)
    print(name)
    print(f"Jumlah baris data : {total:,}")
    print(f"Jumlah kolom      : {len(cols)}")
    print("Kolom             :", cols)
    print("\n3 baris pertama (dibaca sebagai teks):")
    print(pd.read_csv(fp, nrows=3, dtype=str).T)

# 3) Perbandingan
a, b = (info[f]["cols"] for f in FILES)
print("=" * 60)
print("Nama & urutan kolom identik :", a == b)
print("Hanya di 100k               :", [c for c in a if c not in b])
print("Hanya di combined           :", [c for c in b if c not in a])