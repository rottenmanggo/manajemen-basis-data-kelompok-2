"""Local, synthetic authentication demo. Never uses LogiTrack business data."""
from pathlib import Path
from getpass import getpass
from secrets import token_hex, token_urlsafe
from importlib.metadata import version
import sys
import mysql.connector
from argon2 import PasswordHasher, Type
from argon2.exceptions import VerifyMismatchError

OUT = Path(__file__).resolve().parents[1] / "evidence" / "08_mysql80_auth_security"
PH = PasswordHasher(time_cost=2, memory_cost=19456, parallelism=1, type=Type.ID)

def main():
    OUT.mkdir(parents=True, exist_ok=True)
    with (OUT / "auth_demo_test.txt").open("w", encoding="utf-8") as log:
        def emit(message):
            print(message, flush=True)
            log.write(message + "\n")
            log.flush()
        def check(name, passed):
            emit(f"{name}: {'PASS' if passed else 'FAIL'}")
            if not passed:
                raise RuntimeError(name)
        conn = None
        try:
            emit(f"argon2-cffi={version('argon2-cffi')}; mysql-connector-python={version('mysql-connector-python')}")
            conn = mysql.connector.connect(host="localhost", port=3307,
                user="lt_auth_demo", password=getpass("MySQL lt_auth_demo password: "),
                database="logitrack_security_demo", ssl_disabled=False,
                use_pure=True, connection_timeout=10, autocommit=False)
            with conn.cursor() as c:
                c.execute("SELECT VERSION(), @@port, CURRENT_USER(), DATABASE()")
                server, port, user, db = c.fetchone()
                emit(f"Server={server}; port={port}; account={user}; schema={db}")
                check("ENV-01 expected local target", server.startswith("8.0.") and port == 3307 and user == "lt_auth_demo@localhost" and db == "logitrack_security_demo")
                c.execute("SHOW SESSION STATUS LIKE 'Ssl_version'")
                tls = c.fetchone()[1]
                c.execute("SHOW SESSION STATUS LIKE 'Ssl_cipher'")
                cipher = c.fetchone()[1]
                emit(f"TLS={tls}; cipher={cipher}")
                check("TLS-01 encrypted connection", bool(tls and cipher))
            tag = token_hex(6)
            a, b = "demo_a_" + tag, "demo_b_" + tag
            password = token_urlsafe(32)
            h1, h2 = PH.hash(password), PH.hash(password)
            with conn.cursor(prepared=True) as c:
                def stored_hash(username):
                    c.execute("SELECT password_hash FROM app_users WHERE username = %s", (username,))
                    rows = c.fetchall()
                    return rows[0][0] if len(rows) == 1 else None
                def login(username, candidate):
                    found = stored_hash(username)
                    # Dummy verification for unknown users; not a full production auth flow.
                    try:
                        verified = PH.verify(found if found is not None else h1, candidate)
                    except VerifyMismatchError:
                        verified = False
                    return found is not None and verified
                c.execute("INSERT INTO app_users (username,password_hash) VALUES (%s,%s)", (a,h1))
                c.execute("INSERT INTO app_users (username,password_hash) VALUES (%s,%s)", (b,h2))
                x,y = stored_hash(a),stored_hash(b)
                emit(f"Synthetic demo pair: {a}, {b}")
                check("HASH-01 Argon2id encoded hashes stored, no plaintext", x == h1 and y == h2 and x.startswith("$argon2id$") and y.startswith("$argon2id$") and x != password and y != password)
                check("HASH-02 distinct salt for same password", x.split('$')[4] != y.split('$')[4])
                check("AUTH-01 correct password accepted", login(a,password) and login(b,password))
                check("AUTH-02 wrong password rejected", not login(a,password + "wrong"))
                check("AUTH-03 unknown username rejected", not login("missing_"+tag,password))
                emit("Lookup uses cursor(prepared=True), fixed SQL and a bound username parameter.")
                check("SQLI-01 SQL-like input treated as literal", stored_hash("' OR 1=1 -- ") is None and not login("' OR 1=1 -- ",password))
                check("SQLI-02 legitimate login still works", login(a,password))
            with conn.cursor() as c:
                try:
                    c.execute("SELECT awb FROM logistik_db.shipments WHERE 1=0")
                    c.fetchall()
                    denied = False
                except mysql.connector.Error as e:
                    emit(f"Business-table access error={e.errno}")
                    denied = e.errno in (1044,1142,1143)
                check("PRIV-01 business table inaccessible", denied)
                c.execute("SHOW SESSION STATUS LIKE 'Com_stmt_execute'")
                count = int(c.fetchone()[1])
                emit(f"Com_stmt_execute={count}")
                check("SQLI-03 server prepared executions observed", count > 0)
            conn.commit()
            emit("RESULT: ALL DEMO CHECKS PASS; two synthetic hashes committed.")
            return 0
        except Exception as e:
            if conn is not None:
                conn.rollback()
            # Do not print exception text: it may contain sensitive input.
            emit(f"RESULT: FAIL ({type(e).__name__}; errno={getattr(e,'errno','n/a')}); inspect configuration.")
            return 1
        finally:
            if conn is not None:
                conn.close()

if __name__ == "__main__":
    sys.exit(main())
