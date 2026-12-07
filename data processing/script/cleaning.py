import sys
from collections import Counter
import pandas as pd
from pathlib import Path

BASE = Path(__file__).parent
NAME = sys.argv[1] if len(sys.argv) > 1 else "logistics_dataset_100k.csv"
STEM = Path(NAME).stem
SRC = BASE / "raw" / NAME
OUT_CLEAN = BASE / "clean" / f"{STEM}_clean.csv"
OUT_DUP = BASE / "clean" / f"{STEM}_duplicates_removed.csv"
OUT_LOG = BASE / "reports" / f"cleaning_log_{STEM}.txt"

COLS = ["AWB", "Shipper", "Shipper_Address", "Customer_Platform",
        "Payment_Method", "Origin_Branch", "Destination_Branch",
        "Destination_Address", "Requested_Pickup_Date", "Pickup_Status",
        "Actual_Pickup_Date", "Pickup_Delay_Days", "Inbound_Origin_Time",
        "Outbound_Origin_Time", "Inbound_Dest_Time", "Outbound_Dest_Time",
        "Delivery_Status"]
DATES = ["Requested_Pickup_Date", "Actual_Pickup_Date"]
TIMES = ["Inbound_Origin_Time", "Outbound_Origin_Time",
         "Inbound_Dest_Time", "Outbound_Dest_Time"]

first_row = {}          # AWB -> nomor baris kemunculan pertama
stats = Counter()
offset = 0
first_write = True

reader = pd.read_csv(SRC, dtype=str, chunksize=200_000,
                     keep_default_na=False, na_values=[""])
for ch in reader:
    n = len(ch)
    ch["source_row"] = range(offset + 1, offset + n + 1)   # 1 = baris data pertama
    offset += n
    stats["baris dibaca"] += n

    # Aturan 6: spasi pinggir (hanya menghitung perubahan)
    for c in COLS:
        s = ch[c]
        t = s.str.strip()
        stats[f"spasi dirapikan: {c}"] += (s.notna() & (s != t)).sum()
        ch[c] = t

    # Aturan 1-2: dedup AWB (simpan kemunculan pertama)
    seen_before = ch["AWB"].map(first_row).notna()
    dup_in_chunk = ch["AWB"].duplicated(keep="first")
    keep = ~seen_before & ~dup_in_chunk
    first_row.update(zip(ch.loc[keep, "AWB"], ch.loc[keep, "source_row"]))

    dups = ch.loc[~keep, ["AWB", "source_row"]].copy()
    dups["kept_source_row"] = dups["AWB"].map(first_row)
    dups.to_csv(OUT_DUP, mode="w" if first_write else "a",
                header=first_write, index=False)

    kept = ch.loc[keep].copy()
    stats["baris dipertahankan"] += len(kept)
    stats["baris dibuang (AWB berulang)"] += len(dups)

    # Aturan 4: Pickup_Delay_Days -> bilangan bulat
    raw = kept["Pickup_Delay_Days"]
    d = pd.to_numeric(raw, errors="coerce")
    if (raw.notna() & d.isna()).any() or (d.dropna() % 1 != 0).any():
        raise ValueError("Pickup_Delay_Days berisi nilai non-numerik/pecahan")
    kept["Pickup_Delay_Days"] = d.astype("Int64")

    # Aturan 5: format tanggal & waktu (gagal parse -> berhenti, tidak ditebak)
    for c, fmt in [(x, "%Y-%m-%d") for x in DATES] + \
                   [(x, "%Y-%m-%d %H:%M:%S.%f") for x in TIMES]:
        p = pd.to_datetime(kept[c], errors="coerce", format="ISO8601")
        if (kept[c].notna() & p.isna()).any():
            raise ValueError(f"Format tidak valid di kolom {c}")
        new = p.dt.strftime(fmt)
        stats[f"format diubah: {c}"] += (kept[c].notna() & (new != kept[c])).sum()
        kept[c] = new

    kept[COLS + ["source_row"]].to_csv(
        OUT_CLEAN, mode="w" if first_write else "a",
        header=first_write, index=False)
    first_write = False

# ---------- Log ----------
L = [f"CLEANING: {NAME}"]
for k, v in stats.items():
    L.append(f"{k:50s}{v:>12,}")
L.append(f"{'Rekonsiliasi: dipertahankan + dibuang = dibaca':50s}"
         f"{str(stats['baris dipertahankan'] + stats['baris dibuang (AWB berulang)'] == stats['baris dibaca']):>12s}")
text = "\n".join(L)
print(text)
OUT_LOG.write_text(text, encoding="utf-8")