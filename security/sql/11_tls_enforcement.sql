-- ============================================================================
-- 11_tls_enforcement.sql
-- LogiTrack Database Security | Bagian 3.4: TLS / Encryption in Transit (R-05)
-- DBMS: MySQL 8.0 / 8.4
-- Prasyarat: Jalankan sebagai root/DBA di instance MySQL lokal pengujian.
-- ============================================================================

USE logistik_db;

-- ----------------------------------------------------------------------------
-- TLS-01: Audit status REQUIRE SSL (kolom ssl_type) pada seluruh akun
-- Target: Seluruh akun operasional lt_% harus memiliki ssl_type = 'ANY'
--         atau lebih ketat (bukan kosong '').
-- ----------------------------------------------------------------------------
SELECT
  User,
  Host,
  plugin,
  account_locked,
  CASE
    WHEN ssl_type = '' THEN 'NONE (TIDAK WAJIB TLS)'
    ELSE ssl_type
  END AS tls_requirement
FROM mysql.user
WHERE User LIKE 'lt\_%' ESCAPE '\\'
   OR User = 'root'
ORDER BY User, Host;

-- ----------------------------------------------------------------------------
-- TLS-02: Pemeriksaan konfigurasi TLS pada server dan sesi aktif saat ini
-- ----------------------------------------------------------------------------
SHOW VARIABLES LIKE 'have_ssl';
SHOW VARIABLES LIKE 'tls_version';
SHOW VARIABLES LIKE 'require_secure_transport';
SHOW VARIABLES LIKE 'ssl_ca';
SHOW VARIABLES LIKE 'ssl_cert';
SHOW VARIABLES LIKE 'ssl_key';

SHOW SESSION STATUS LIKE 'Ssl_version';
SHOW SESSION STATUS LIKE 'Ssl_cipher';

-- ----------------------------------------------------------------------------
-- REFERENSI PENEGAKAN TLS PER AKUN (jalankan hanya jika ada akun operasional
-- yang ssl_type-nya masih kosong; sesuaikan nama user@host dengan hasil TLS-01)
-- ----------------------------------------------------------------------------
-- ALTER USER 'lt_manager_demo'@'localhost' REQUIRE SSL;
-- ALTER USER 'lt_admin_demo'@'localhost'   REQUIRE SSL;
-- ALTER USER 'lt_staff_jkt_demo'@'localhost' REQUIRE SSL;
-- ALTER USER 'lt_staff_plm_demo'@'localhost' REQUIRE SSL;
-- ALTER USER 'lt_shipper_demo'@'localhost' REQUIRE SSL;
-- ALTER USER 'lt_courier_demo'@'localhost' REQUIRE SSL;
-- FLUSH PRIVILEGES;

-- ----------------------------------------------------------------------------
-- TLS-05 (OPSIONAL - UJI GLOBAL TRANSPORT SECURITY):
-- Mengaktifkan require_secure_transport = ON memaksa SELURUH koneksi TCP/socket
-- ke MySQL Server memakai TLS (termasuk akun selain lt_*).
-- Hati-hati: jalankan hanya jika yakin klien Anda memakai TLS.
-- ----------------------------------------------------------------------------
-- SET PERSIST require_secure_transport = ON;
-- SHOW VARIABLES LIKE 'require_secure_transport';

-- Untuk mengembalikan ke kondisi awal setelah pengujian jika diperlukan:
-- SET PERSIST require_secure_transport = OFF;
