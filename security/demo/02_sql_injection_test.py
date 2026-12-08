#!/usr/bin/env python3
"""
LogiTrack Database Security | Bagian 3.2: Pengujian Pencegahan SQL Injection (R-02)

Mendukung dua mode eksekusi:
  1. --mode demo-sqlite (default): berjalan in-memory tanpa dependensi eksternal
     menggunakan skema cerminan SHIPMENTS, BRANCHES, DELIVERY_STATUSES.
  2. --mode mysql: menguji query read-only ke logistik_db lokal via TLS menggunakan
     variabel lingkungan DB_HOST, DB_PORT, DB_USER, DB_PASS, DB_NAME, DB_SSL_CA.

Tujuan pengujian:
  - Memperlihatkan dampak query rentan (string concatenation) secara terkendali (read-only).
  - Membuktikan efektivitas mitigasi berlapis: validasi input regex AWB + parameterized query.
"""

import argparse
import getpass
import os
import re
import sqlite3
import sys
from typing import Any, List, Optional, Tuple


AWB_PATTERN = re.compile(r"^[A-Za-z0-9_-]{3,20}$")


def validate_awb(raw_awb: str) -> Tuple[bool, str]:
    """Validasi allowlist format AWB sebelum mencapai lapisan query."""
    if not isinstance(raw_awb, str):
        return False, "Tipe input bukan string"
    if not AWB_PATTERN.match(raw_awb):
        return False, "Format AWB tidak sesuai pola ^[A-Za-z0-9_-]{3,20}$"
    return True, "Valid"


# ---------------------------------------------------------------------------
# Adapter Database (SQLite In-Memory vs MySQL)
# ---------------------------------------------------------------------------

class DemoSQLiteAdapter:
    def __init__(self) -> None:
        self.conn = sqlite3.connect(":memory:")
        self._seed()

    def _seed(self) -> None:
        cur = self.conn.cursor()
        cur.executescript(
            """
            CREATE TABLE BRANCHES (
              branch_id INTEGER PRIMARY KEY,
              branch_code TEXT NOT NULL
            );
            CREATE TABLE DELIVERY_STATUSES (
              delivery_status_id INTEGER PRIMARY KEY,
              status_name TEXT NOT NULL
            );
            CREATE TABLE SHIPMENTS (
              awb TEXT PRIMARY KEY,
              origin_branch_id INTEGER NOT NULL,
              destination_branch_id INTEGER NOT NULL,
              delivery_status_id INTEGER,
              destination_address TEXT NOT NULL
            );
            INSERT INTO BRANCHES VALUES (5, 'JKT'), (6, 'JOG'), (11, 'PLM');
            INSERT INTO DELIVERY_STATUSES VALUES (6, 'dalam pengiriman'), (9, 'diterima');
            INSERT INTO SHIPMENTS VALUES
              ('AWB0000001', 5, 6, 9, 'Jl. Malioboro No. 1, Yogyakarta'),
              ('AWB0000002', 5, 11, 6, 'Jl. Sudirman No. 25, Palembang'),
              ('AWB0000003', 11, 5, 9, 'Jl. Thamrin No. 10, Jakarta');
            """
        )
        self.conn.commit()
        cur.close()

    def vulnerable_lookup(self, raw_input: str) -> List[Tuple[Any, ...]]:
        # SENGAJA RENTAN (hanya untuk demonstrasi uji read-only terisolasi)
        query = (
            "SELECT sh.awb, bo.branch_code, bd.branch_code, COALESCE(ds.status_name, 'NULL') "
            "FROM SHIPMENTS sh "
            "JOIN BRANCHES bo ON sh.origin_branch_id = bo.branch_id "
            "JOIN BRANCHES bd ON sh.destination_branch_id = bd.branch_id "
            "LEFT JOIN DELIVERY_STATUSES ds ON sh.delivery_status_id = ds.delivery_status_id "
            f"WHERE sh.awb = '{raw_input}'"
        )
        cur = self.conn.cursor()
        try:
            cur.execute(query)
            return cur.fetchall()
        finally:
            cur.close()

    def safe_lookup(self, raw_input: str) -> List[Tuple[Any, ...]]:
        query = (
            "SELECT sh.awb, bo.branch_code, bd.branch_code, COALESCE(ds.status_name, 'NULL') "
            "FROM SHIPMENTS sh "
            "JOIN BRANCHES bo ON sh.origin_branch_id = bo.branch_id "
            "JOIN BRANCHES bd ON sh.destination_branch_id = bd.branch_id "
            "LEFT JOIN DELIVERY_STATUSES ds ON sh.delivery_status_id = ds.delivery_status_id "
            "WHERE sh.awb = ?"
        )
        cur = self.conn.cursor()
        try:
            cur.execute(query, (raw_input,))
            return cur.fetchall()
        finally:
            cur.close()

    def count_shipments(self) -> int:
        cur = self.conn.cursor()
        try:
            cur.execute("SELECT COUNT(*) FROM SHIPMENTS")
            return int(cur.fetchone()[0])
        finally:
            cur.close()

    def get_sample_awb(self) -> str:
        cur = self.conn.cursor()
        try:
            cur.execute("SELECT awb FROM SHIPMENTS ORDER BY awb ASC LIMIT 1")
            return str(cur.fetchone()[0])
        finally:
            cur.close()

    def close(self) -> None:
        self.conn.close()


class MySQLAdapter:
    def __init__(self) -> None:
        host = os.environ.get("DB_HOST", "127.0.0.1")
        port = int(os.environ.get("DB_PORT", "3306"))
        user = os.environ.get("DB_USER") or input("MySQL username: ").strip()
        password = os.environ.get("DB_PASS")
        if password is None:
            password = getpass.getpass(f"MySQL password untuk {user}: ")
        database = os.environ.get("DB_NAME", "logistik_db")
        ssl_ca = os.environ.get("DB_SSL_CA")

        try:
            import mysql.connector
            ssl_cfg = {"ssl_disabled": False}
            if ssl_ca:
                ssl_cfg["ssl_ca"] = ssl_ca
            self.conn = mysql.connector.connect(
                host=host, port=port, user=user, password=password, database=database, **ssl_cfg
            )
        except ImportError:
            import pymysql
            ssl_opts = {"ca": ssl_ca} if ssl_ca else {"check_hostname": False}
            self.conn = pymysql.connect(
                host=host, port=port, user=user, password=password, database=database, ssl=ssl_opts
            )

    def vulnerable_lookup(self, raw_input: str) -> List[Tuple[Any, ...]]:
        # SENGAJA RENTAN (hanya SELECT read-only dengan LIMIT 10 agar output ringkas)
        query = (
            "SELECT sh.awb, bo.branch_code, bd.branch_code, COALESCE(ds.status_name, 'NULL') "
            "FROM SHIPMENTS sh "
            "JOIN BRANCHES bo ON sh.origin_branch_id = bo.branch_id "
            "JOIN BRANCHES bd ON sh.destination_branch_id = bd.branch_id "
            "LEFT JOIN DELIVERY_STATUSES ds ON sh.delivery_status_id = ds.delivery_status_id "
            f"WHERE sh.awb = '{raw_input}' LIMIT 10"
        )
        cur = self.conn.cursor()
        try:
            cur.execute(query)
            return cur.fetchall()
        finally:
            cur.close()

    def safe_lookup(self, raw_input: str) -> List[Tuple[Any, ...]]:
        query = (
            "SELECT sh.awb, bo.branch_code, bd.branch_code, COALESCE(ds.status_name, 'NULL') "
            "FROM SHIPMENTS sh "
            "JOIN BRANCHES bo ON sh.origin_branch_id = bo.branch_id "
            "JOIN BRANCHES bd ON sh.destination_branch_id = bd.branch_id "
            "LEFT JOIN DELIVERY_STATUSES ds ON sh.delivery_status_id = ds.delivery_status_id "
            "WHERE sh.awb = %s LIMIT 10"
        )
        cur = self.conn.cursor()
        try:
            cur.execute(query, (raw_input,))
            return cur.fetchall()
        finally:
            cur.close()

    def count_shipments(self) -> int:
        cur = self.conn.cursor()
        try:
            cur.execute("SELECT COUNT(*) FROM SHIPMENTS")
            return int(cur.fetchone()[0])
        finally:
            cur.close()

    def get_sample_awb(self) -> str:
        cur = self.conn.cursor()
        try:
            cur.execute("SELECT awb FROM SHIPMENTS ORDER BY awb ASC LIMIT 1")
            return str(cur.fetchone()[0])
        finally:
            cur.close()

    def close(self) -> None:
        self.conn.close()


# ---------------------------------------------------------------------------
# Suite Pengujian SQLI-01 .. SQLI-06
# ---------------------------------------------------------------------------

def run_tests(mode: str) -> int:
    print(f"[INFO] Mode pengujian SQL Injection: {mode}")
    db = MySQLAdapter() if mode == "mysql" else DemoSQLiteAdapter()

    initial_count = db.count_shipments()
    sample_awb = db.get_sample_awb()
    print(f"[INFO] Jumlah baris awal SHIPMENTS: {initial_count} | AWB sampel: {sample_awb}")

    results: List[Tuple[str, str, str, str]] = []

    # SQLI-01: Input AWB valid pada parameterized query
    valid_ok, _ = validate_awb(sample_awb)
    rows_normal = db.safe_lookup(sample_awb) if valid_ok else []
    s1_pass = valid_ok and len(rows_normal) == 1 and rows_normal[0][0] == sample_awb
    results.append((
        "SQLI-01",
        "Pencarian AWB valid (parameterized)",
        f"valid={valid_ok}, rows={len(rows_normal)} ({rows_normal[0][0] if rows_normal else '-'})",
        "PASS" if s1_pass else "FAIL",
    ))

    # SQLI-02: Baseline kerentanan tautology pada string concatenation
    tautology_payload = "' OR '1'='1"
    rows_vuln = db.vulnerable_lookup(tautology_payload)
    s2_pass = len(rows_vuln) > 1
    results.append((
        "SQLI-02",
        "Demonstrasi query rentan (tautology)",
        f"bocor {len(rows_vuln)} baris tanpa tahu AWB",
        "PASS" if s2_pass else "FAIL",
    ))

    # SQLI-03: Payload tautology pada parameterized query (tanpa validator, uji layer DB)
    rows_param_taut = db.safe_lookup(tautology_payload)
    s3_pass = len(rows_param_taut) == 0
    results.append((
        "SQLI-03",
        "Parameterized query menolak tautology",
        f"rows={len(rows_param_taut)} (diperlakukan sebagai literal)",
        "PASS" if s3_pass else "FAIL",
    ))

    # SQLI-04: Payload UNION SELECT pada parameterized query
    union_payload = "' UNION SELECT 'FAKE', 'X', 'Y', user() -- "
    rows_param_union = db.safe_lookup(union_payload)
    s4_pass = len(rows_param_union) == 0
    results.append((
        "SQLI-04",
        "Parameterized query menolak UNION SELECT",
        f"rows={len(rows_param_union)} (tidak dieksekusi)",
        "PASS" if s4_pass else "FAIL",
    ))

    # SQLI-05: Input validation allowlist menolak seluruh payload berbahaya sebelum ke DB
    payloads = [
        tautology_payload,
        union_payload,
        "AWB1'; DROP TABLE SHIPMENTS; --",
        "AWB1 OR 1=1",
    ]
    rejected_all = all(not validate_awb(p)[0] for p in payloads)
    results.append((
        "SQLI-05",
        "Validator regex AWB menolak payload SQLi",
        f"{len(payloads)}/{len(payloads)} payload ditolak = {rejected_all}",
        "PASS" if rejected_all else "FAIL",
    ))

    # SQLI-06: Stacked query berbahaya pada parameterized query & verifikasi integritas tabel
    stacked_payload = "AWB0000001'; DROP TABLE SHIPMENTS; --"
    rows_stacked = db.safe_lookup(stacked_payload)
    after_count = db.count_shipments()
    s6_pass = len(rows_stacked) == 0 and after_count == initial_count
    results.append((
        "SQLI-06",
        "Stacked query DROP TABLE tidak berdampak",
        f"rows={len(rows_stacked)}, jumlah SHIPMENTS tetap {after_count}",
        "PASS" if s6_pass else "FAIL",
    ))

    print("\n=== HASIL PENGUJIAN PENCEGAHAN SQL INJECTION ===")
    print(f"{'ID':<8} | {'Skenario':<42} | {'Hasil Aktual':<50} | {'Status'}")
    print("-" * 116)
    for tid, desc, actual, status in results:
        print(f"{tid:<8} | {desc:<42} | {actual:<50} | {status}")

    db.close()
    all_passed = all(r[3] == "PASS" for r in results)
    print(f"\nRingkasan: {sum(1 for r in results if r[3] == 'PASS')}/{len(results)} PASS")
    return 0 if all_passed else 1


def main() -> int:
    parser = argparse.ArgumentParser(description="Pengujian Pencegahan SQL Injection LogiTrack")
    parser.add_argument(
        "--mode",
        choices=["demo-sqlite", "mysql"],
        default="demo-sqlite",
        help="demo-sqlite (in-memory tanpa DB) atau mysql (ke logistik_db)",
    )
    args = parser.parse_args()
    return run_tests(args.mode)


if __name__ == "__main__":
    sys.exit(main())
