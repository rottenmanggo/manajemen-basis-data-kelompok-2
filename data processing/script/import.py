import argparse
import csv
import getpass
import time
from pathlib import Path

import pandas as pd
import pymysql

BASE = Path(__file__).parent

ap = argparse.ArgumentParser()
ap.add_argument("file", help="nama file di folder clean, mis. sample_1000.csv")
ap.add_argument("--limit", type=int, default=None, help="hanya N baris pertama")
ap.add_argument("--truncate", action="store_true", help="kosongkan stg_shipments dulu")
ap.add_argument("--batch", type=int, default=10_000)
ap.add_argument("--host", default="localhost")
ap.add_argument("--user", default="root")
ap.add_argument("--db", default="logitrack_staging")
args = ap.parse_args()

SRC = BASE / "clean" / args.file
tag = Path(args.file).stem + (f"_limit{args.limit}" if args.limit else "")
LOG = BASE / "reports" / f"import_log_{tag}.txt"
ERR = BASE / "reports" / f"import_errors_{tag}.csv"

pw = getpass.getpass(f"Password MySQL untuk {args.user}: ")
conn = pymysql.connect(host=args.host, user=args.user, password=pw,
                       database=args.db, charset="utf8mb4", autocommit=False)
cur = conn.cursor()

if args.truncate:
    cur.execute("TRUNCATE TABLE stg_shipments")
    conn.commit()
    print("stg_shipments dikosongkan.")

# Sel kosong -> None (NULL di MySQL). Teks 'N/A' tetap teks.
reader = pd.read_csv(SRC, dtype=str, chunksize=args.batch,
                     keep_default_na=False, na_values=[""], nrows=args.limit)

ok = failed = 0
errors = []
sql = None
t0 = time.perf_counter()

for ch in reader:
    if sql is None:
        cols = list(ch.columns)
        i_src = cols.index("source_row")
        sql = (f"INSERT INTO stg_shipments ({', '.join(cols)}) "
               f"VALUES ({', '.join(['%s'] * len(cols))})")

    rows = [[None if pd.isna(v) else v for v in r]
            for r in ch.itertuples(index=False, name=None)]
    try:
        cur.executemany(sql, rows)
        conn.commit()
        ok += len(rows)
    except Exception:
        conn.rollback()
        # Ulangi per baris untuk menemukan baris yang bermasalah
        for r in rows:
            try:
                cur.execute(sql, r)
                conn.commit()
                ok += 1
            except Exception as e:
                conn.rollback()
                failed += 1
                errors.append((r[i_src], r[0], str(e)[:200]))
    print(f"\r{ok + failed:,} baris diproses...", end="", flush=True)

elapsed = time.perf_counter() - t0
cur.execute("SELECT COUNT(*) FROM stg_shipments")
in_db = cur.fetchone()[0]
conn.close()

if errors:
    with open(ERR, "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(["source_row", "AWB", "error"])
        w.writerows(errors)

lines = [
    f"IMPORT: {args.file}" + (f" (limit {args.limit:,})" if args.limit else ""),
    f"Baris berhasil     : {ok:,}",
    f"Baris gagal        : {failed:,}",
    f"Jumlah di database : {in_db:,}",
    f"Waktu              : {elapsed:,.1f} detik ({ok / elapsed:,.0f} baris/detik)",
    f"Ukuran batch       : {args.batch:,}",
]
text = "\n".join(lines)
print("\n" + text)
LOG.write_text(text, encoding="utf-8")
if errors:
    print(f"Baris gagal dicatat di: {ERR}")