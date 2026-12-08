#!/usr/bin/env python3
"""
LogiTrack Database Security | Bagian 3.1: Pengujian Password Hashing Aplikasi (R-03)

Mendukung dua mode eksekusi:
  1. --mode standalone (default): berjalan tanpa dependensi eksternal (in-memory)
     untuk memverifikasi hashing, salt unik, autentikasi positif/negatif, dan
     penolakan hash rusak/kosong.
  2. --mode mysql: menyimpan dan memverifikasi akun uji pada tabel logistik_db.app_users
     menggunakan variabel lingkungan DB_HOST, DB_PORT, DB_USER, DB_PASS, DB_NAME,
     dan opsional DB_SSL_CA (tanpa kredensial hardcoded).

Prioritas algoritma hashing: Argon2id (argon2-cffi) -> bcrypt -> scrypt/PBKDF2-HMAC-SHA256 (stdlib).
"""

import argparse
import base64
import getpass
import hashlib
import hmac
import os
import sys
from typing import Dict, List, Optional, Tuple


# ---------------------------------------------------------------------------
# Abstraksi Hashing & Verifikasi
# ---------------------------------------------------------------------------

def detect_hash_backend() -> str:
    try:
        import argon2  # noqa: F401
        return "argon2id"
    except ImportError:
        pass
    try:
        import bcrypt  # noqa: F401
        return "bcrypt"
    except ImportError:
        pass
    if hasattr(hashlib, "scrypt"):
        return "scrypt-stdlib"
    return "pbkdf2-sha256-stdlib"


def hash_password(password: str, backend: str) -> Tuple[str, str]:
    """Mengembalikan (password_hash_string, nama_algoritma)."""
    if backend == "argon2id":
        from argon2 import PasswordHasher
        ph = PasswordHasher(time_cost=3, memory_cost=65536, parallelism=2)
        return ph.hash(password), "argon2id"

    if backend == "bcrypt":
        import bcrypt
        salt = bcrypt.gensalt(rounds=12)
        hashed = bcrypt.hashpw(password.encode("utf-8"), salt).decode("ascii")
        return hashed, "bcrypt"

    salt_bytes = os.urandom(16)
    salt_b64 = base64.b64encode(salt_bytes).decode("ascii")

    if backend == "scrypt-stdlib":
        n, r, p = 16384, 8, 1
        dk = hashlib.scrypt(password.encode("utf-8"), salt=salt_bytes, n=n, r=r, p=p, dklen=32)
        dk_b64 = base64.b64encode(dk).decode("ascii")
        return f"$scrypt$ln=14,r={r},p={p}${salt_b64}${dk_b64}", "scrypt"

    iterations = 600000
    dk = hashlib.pbkdf2_hmac("sha256", password.encode("utf-8"), salt_bytes, iterations, dklen=32)
    dk_b64 = base64.b64encode(dk).decode("ascii")
    return f"$pbkdf2-sha256$i={iterations}${salt_b64}${dk_b64}", "pbkdf2-sha256"


def verify_password(password: str, stored_hash: Optional[str]) -> bool:
    """Memverifikasi password terhadap hash tersimpan; mengembalikan False jika format tidak valid."""
    if not stored_hash or not isinstance(stored_hash, str):
        return False

    try:
        if stored_hash.startswith("$argon2"):
            from argon2 import PasswordHasher
            from argon2.exceptions import VerifyMismatchError, InvalidHashError
            ph = PasswordHasher()
            try:
                return bool(ph.verify(stored_hash, password))
            except (VerifyMismatchError, InvalidHashError):
                return False

        if stored_hash.startswith(("$2a$", "$2b$", "$2y$")):
            import bcrypt
            return bool(bcrypt.checkpw(password.encode("utf-8"), stored_hash.encode("ascii")))

        if stored_hash.startswith("$scrypt$"):
            parts = stored_hash.split("$")
            if len(parts) != 5:
                return False
            params = dict(item.split("=") for item in parts[2].split(","))
            n = 1 << int(params["ln"])
            r = int(params["r"])
            p = int(params["p"])
            salt_bytes = base64.b64decode(parts[3].encode("ascii"))
            expected = base64.b64decode(parts[4].encode("ascii"))
            actual = hashlib.scrypt(password.encode("utf-8"), salt=salt_bytes, n=n, r=r, p=p, dklen=len(expected))
            return hmac.compare_digest(actual, expected)

        if stored_hash.startswith("$pbkdf2-sha256$"):
            parts = stored_hash.split("$")
            if len(parts) != 5:
                return False
            iterations = int(parts[2].split("=")[1])
            salt_bytes = base64.b64decode(parts[3].encode("ascii"))
            expected = base64.b64decode(parts[4].encode("ascii"))
            actual = hashlib.pbkdf2_hmac("sha256", password.encode("utf-8"), salt_bytes, iterations, dklen=len(expected))
            return hmac.compare_digest(actual, expected)
    except Exception:
        return False

    return False


# ---------------------------------------------------------------------------
# Penyimpanan Uji (Standalone vs MySQL)
# ---------------------------------------------------------------------------

class InMemoryUserStore:
    def __init__(self) -> None:
        self.rows: Dict[str, Dict[str, str]] = {}

    def upsert_user(self, username: str, role_name: str, password_hash: str, algo: str) -> None:
        self.rows[username] = {
            "username": username,
            "role_name": role_name,
            "password_hash": password_hash,
            "hash_algorithm": algo,
        }

    def get_user(self, username: str) -> Optional[Dict[str, str]]:
        return self.rows.get(username)

    def list_users(self) -> List[Dict[str, str]]:
        return list(self.rows.values())


class MySQLUserStore:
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
                host=host,
                port=port,
                user=user,
                password=password,
                database=database,
                **ssl_cfg,
            )
            self._driver = "mysql-connector"
        except ImportError:
            import pymysql
            ssl_opts = {"ca": ssl_ca} if ssl_ca else {"check_hostname": False}
            self.conn = pymysql.connect(
                host=host,
                port=port,
                user=user,
                password=password,
                database=database,
                ssl=ssl_opts,
                autocommit=False,
            )
            self._driver = "pymysql"

    def upsert_user(self, username: str, role_name: str, password_hash: str, algo: str) -> None:
        sql = """
            INSERT INTO app_users (username, role_name, password_hash, hash_algorithm, is_active)
            VALUES (%s, %s, %s, %s, 1)
            ON DUPLICATE KEY UPDATE
              role_name = VALUES(role_name),
              password_hash = VALUES(password_hash),
              hash_algorithm = VALUES(hash_algorithm),
              is_active = 1
        """
        cur = self.conn.cursor()
        try:
            cur.execute(sql, (username, role_name, password_hash, algo))
            self.conn.commit()
        finally:
            cur.close()

    def get_user(self, username: str) -> Optional[Dict[str, str]]:
        sql = "SELECT username, role_name, password_hash, hash_algorithm FROM app_users WHERE username = %s AND is_active = 1"
        cur = self.conn.cursor()
        try:
            cur.execute(sql, (username,))
            row = cur.fetchone()
            if not row:
                return None
            return {
                "username": row[0],
                "role_name": row[1],
                "password_hash": row[2],
                "hash_algorithm": row[3],
            }
        finally:
            cur.close()

    def list_users(self) -> List[Dict[str, str]]:
        sql = "SELECT username, role_name, password_hash, hash_algorithm FROM app_users ORDER BY app_user_id"
        cur = self.conn.cursor()
        try:
            cur.execute(sql)
            return [
                {
                    "username": r[0],
                    "role_name": r[1],
                    "password_hash": r[2],
                    "hash_algorithm": r[3],
                }
                for r in cur.fetchall()
            ]
        finally:
            cur.close()

    def close(self) -> None:
        self.conn.close()


# ---------------------------------------------------------------------------
# Suite Pengujian HASH-01 .. HASH-06
# ---------------------------------------------------------------------------

def run_tests(mode: str) -> int:
    backend = detect_hash_backend()
    print(f"[INFO] Mode: {mode} | Algoritma aktif: {backend}")

    if mode == "mysql":
        store = MySQLUserStore()
    else:
        store = InMemoryUserStore()

    # Password sintetis khusus pengujian (bukan kredensial produksi)
    shared_secret_demo = "LogiTrack_Demo_Uji_2026!"
    users_to_create = [
        ("app_staff_jkt_uji", "staff", shared_secret_demo),
        ("app_courier_01_uji", "courier", shared_secret_demo),
    ]

    for uname, role, raw_pw in users_to_create:
        hashed, algo_name = hash_password(raw_pw, backend)
        store.upsert_user(uname, role, hashed, algo_name)

    u1 = store.get_user("app_staff_jkt_uji")
    u2 = store.get_user("app_courier_01_uji")
    assert u1 is not None and u2 is not None

    results: List[Tuple[str, str, str, str]] = []

    # HASH-01: Hash tersimpan bukan plaintext
    h1_ok = (u1["password_hash"] != shared_secret_demo) and (shared_secret_demo not in u1["password_hash"])
    results.append((
        "HASH-01",
        "Penyimpanan kredensial dalam bentuk hash",
        f"algo={u1['hash_algorithm']}, len={len(u1['password_hash'])}, prefix={u1['password_hash'][:22]}...",
        "PASS" if h1_ok else "FAIL",
    ))

    # HASH-02: Salt unik per akun meskipun password identik
    h2_ok = u1["password_hash"] != u2["password_hash"]
    results.append((
        "HASH-02",
        "Salt unik untuk password identik",
        f"hash1 != hash2 -> {h2_ok}",
        "PASS" if h2_ok else "FAIL",
    ))

    # HASH-03: Verifikasi login valid (positif)
    h3_ok = verify_password(shared_secret_demo, u1["password_hash"])
    results.append((
        "HASH-03",
        "Autentikasi dengan password valid",
        f"verify_password = {h3_ok}",
        "PASS" if h3_ok else "FAIL",
    ))

    # HASH-04: Penolakan login dengan password salah (negatif)
    h4_ok = not verify_password("PasswordSalah_999", u1["password_hash"])
    results.append((
        "HASH-04",
        "Penolakan autentikasi password salah",
        f"verify_password = {not h4_ok} (ditolak)",
        "PASS" if h4_ok else "FAIL",
    ))

    # HASH-05: Penolakan hash kosong atau rusak (negatif)
    malformed_rejected = (
        not verify_password(shared_secret_demo, "")
        and not verify_password(shared_secret_demo, None)
        and not verify_password(shared_secret_demo, "plaintext_or_corrupted_hash")
    )
    results.append((
        "HASH-05",
        "Penolakan hash kosong / format rusak",
        f"semua ditolak = {malformed_rejected}",
        "PASS" if malformed_rejected else "FAIL",
    ))

    # HASH-06: Inspeksi seluruh baris untuk memastikan nol kebocoran plaintext
    all_rows = store.list_users()
    no_plaintext_leak = all(
        (shared_secret_demo not in r["password_hash"]) and len(r["password_hash"]) >= 20
        for r in all_rows
    )
    results.append((
        "HASH-06",
        "Audit tabel: tidak ada plaintext tersimpan",
        f"diperiksa {len(all_rows)} akun, aman = {no_plaintext_leak}",
        "PASS" if no_plaintext_leak else "FAIL",
    ))

    print("\n=== HASIL PENGUJIAN PASSWORD HASHING APLIKASI ===")
    print(f"{'ID':<8} | {'Skenario':<42} | {'Hasil Aktual':<52} | {'Status'}")
    print("-" * 118)
    for tid, desc, actual, status in results:
        print(f"{tid:<8} | {desc:<42} | {actual:<52} | {status}")

    if mode == "mysql" and hasattr(store, "close"):
        store.close()

    all_passed = all(r[3] == "PASS" for r in results)
    print(f"\nRingkasan: {sum(1 for r in results if r[3] == 'PASS')}/{len(results)} PASS")
    return 0 if all_passed else 1


def main() -> int:
    parser = argparse.ArgumentParser(description="Pengujian Password Hashing Aplikasi LogiTrack")
    parser.add_argument(
        "--mode",
        choices=["standalone", "mysql"],
        default="standalone",
        help="standalone (in-memory tanpa DB) atau mysql (ke logistik_db.app_users)",
    )
    args = parser.parse_args()
    return run_tests(args.mode)


if __name__ == "__main__":
    sys.exit(main())
