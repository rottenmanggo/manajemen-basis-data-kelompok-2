import sys
import pandas as pd
from pathlib import Path

BASE = Path(__file__).parent
STEM = sys.argv[1] if len(sys.argv) > 1 else "logistics_dataset_100k"
CLEAN = BASE / "clean" / f"{STEM}_clean.csv"
DUP = BASE / "clean" / f"{STEM}_duplicates_removed.csv"
OUT = BASE / "reports" / f"validation_{STEM}.txt"
REJECT = BASE / "clean" / f"{STEM}_rejected.csv"

TIMES = ["Inbound_Origin_Time", "Outbound_Origin_Time",
         "Inbound_Dest_Time", "Outbound_Dest_Time"]
REQUIRED = ["AWB", "Shipper", "Shipper_Address", "Customer_Platform",
            "Payment_Method", "Origin_Branch", "Destination_Branch",
            "Destination_Address", "Requested_Pickup_Date", "Pickup_Status",
            "Actual_Pickup_Date", "Pickup_Delay_Days"]
RE_DATE = r"\d{4}-\d{2}-\d{2}"
RE_TIME = r"\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}\.\d{6}"
VALID_PATTERNS = {"0000", "1100", "1110", "1111"}

viol = {}          # nama aturan -> jumlah baris melanggar
bad_rows = []      # (source_row, aturan)
uniq = {c: set() for c in ["Shipper", "Customer_Platform", "Origin_Branch",
        "Destination_Branch", "Payment_Method", "Pickup_Status",
        "Delivery_Status", "Shipper_Address", "Destination_Address"]}
rows = 0
awb_seen, src_seen = set(), set()
awb_dup = src_dup = 0

def flag(rule, mask, src):
    n = int(mask.sum())
    viol[rule] = viol.get(rule, 0) + n
    if n:
        bad_rows.extend((int(s), rule) for s in src[mask].head(1000))

for ch in pd.read_csv(CLEAN, dtype=str, chunksize=200_000,
                      keep_default_na=False, na_values=[""]):
    rows += len(ch)
    src = ch["source_row"]

    # V2
    flag("V2 AWB kosong/pola salah",
         ~ch["AWB"].fillna("").str.fullmatch(r"AWB\d{7}"), src)
    awb_dup += sum(a in awb_seen for a in ch["AWB"])
    awb_seen.update(ch["AWB"])
    # V3
    flag("V3 source_row bukan bilangan bulat positif",
         ~src.fillna("").str.fullmatch(r"[1-9]\d*"), src)
    src_dup += sum(s in src_seen for s in src)
    src_seen.update(src)
    # V4
    for c in REQUIRED:
        flag(f"V4 NULL pada kolom wajib: {c}", ch[c].isna(), src)
    # V5
    pola = sum((ch[t].notna().astype(int).astype(str) for t in TIMES[1:]),
               ch[TIMES[0]].notna().astype(int).astype(str))
    flag("V5 pola milestone tidak valid", ~pola.isin(VALID_PATTERNS), src)
    # V6
    for c in ["Requested_Pickup_Date", "Actual_Pickup_Date"]:
        flag(f"V6 format salah: {c}",
             ch[c].notna() & ~ch[c].fillna("").str.fullmatch(RE_DATE), src)
    for c in TIMES:
        flag(f"V6 format salah: {c}",
             ch[c].notna() & ~ch[c].fillna("").str.fullmatch(RE_TIME), src)
    # V7
    req = pd.to_datetime(ch["Requested_Pickup_Date"], errors="coerce")
    act = pd.to_datetime(ch["Actual_Pickup_Date"], errors="coerce")
    d = pd.to_numeric(ch["Pickup_Delay_Days"], errors="coerce")
    flag("V7 delay != Actual - Requested", (act - req).dt.days != d, src)
    flag("V7 delay di luar 0-5", ~d.between(0, 5), src)
    # V8
    t = {c: pd.to_datetime(ch[c], errors="coerce") for c in TIMES}
    for a, b in zip(TIMES[:-1], TIMES[1:]):
        flag(f"V8 urutan terbalik: {a} > {b}",
             t[a].notna() & t[b].notna() & (t[a] > t[b]), src)
    # V9
    for c in ["Origin_Branch", "Destination_Branch"]:
        flag(f"V9 kode cabang bukan 3 huruf kapital: {c}",
             ~ch[c].fillna("").str.fullmatch(r"[A-Z]{3}"), src)
    # V10 (kumpulkan nilai unik)
    for c in uniq:
        uniq[c].update(ch[c].dropna())

L = [f"VALIDASI: {CLEAN.name}", f"Baris diperiksa: {rows:,}", ""]
L.append("== Hasil per aturan (jumlah baris melanggar) ==")
L.append(f"{'V1 jumlah baris (harus 1.000.000 untuk combined)':58s}{rows:>12,}")
L.append(f"{'V2 AWB duplikat':58s}{awb_dup:>12,}")
L.append(f"{'V3 source_row duplikat':58s}{src_dup:>12,}")
for k, v in viol.items():
    L.append(f"{k:58s}{v:>12,}")

L.append("\n== V10 jumlah nilai unik ==")
for c, s in uniq.items():
    L.append(f"{c:58s}{len(s):>12,}")

if DUP.exists():
    nd = sum(len(c) for c in pd.read_csv(DUP, dtype=str, chunksize=200_000))
    L.append("\n== V11 rekonsiliasi dengan file duplikat ==")
    L.append(f"{'bersih + dibuang':58s}{rows + nd:>12,}")

total_viol = sum(viol.values()) + awb_dup + src_dup
L.append(f"\nTOTAL pelanggaran: {total_viol:,}")
L.append("STATUS: " + ("LULUS, siap diimpor" if total_viol == 0
                        else "ADA TEMUAN, periksa sebelum import"))

text = "\n".join(L)
print(text)
OUT.write_text(text, encoding="utf-8")

if bad_rows:
    pd.DataFrame(bad_rows, columns=["source_row", "aturan"]).to_csv(
        REJECT, index=False)
    print(f"Baris bermasalah (maks 1000/aturan): {REJECT}")