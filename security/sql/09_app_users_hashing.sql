-- ============================================================================
-- 09_app_users_hashing.sql
-- LogiTrack Database Security | Bagian 3.1: Password Hashing Aplikasi (R-03)
-- DBMS: MySQL 8.0 / 8.4
-- Prasyarat: 01_ddl.sql .. 05_views_procs_triggers.sql sudah dijalankan.
-- Catatan: Tabel app_users terpisah dari mysql.user (autentikasi aplikasi
--          menggunakan Argon2id / bcrypt / scrypt di lapisan aplikasi, BUKAN
--          menyimpan plaintext di database).
-- ============================================================================

USE logistik_db;

CREATE TABLE IF NOT EXISTS app_users (
  app_user_id    INT AUTO_INCREMENT,
  username       VARCHAR(64) NOT NULL,
  role_name      ENUM('admin', 'staff', 'courier', 'manager', 'shipper') NOT NULL,
  password_hash  VARCHAR(255) NOT NULL,
  hash_algorithm VARCHAR(32) NOT NULL,
  is_active      TINYINT(1) NOT NULL DEFAULT 1,
  created_at     TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT pk_app_users PRIMARY KEY (app_user_id),
  CONSTRAINT uk_app_users_username UNIQUE (username),
  CONSTRAINT chk_app_users_hash_nonempty CHECK (CHAR_LENGTH(password_hash) >= 20),
  CONSTRAINT chk_app_users_active CHECK (is_active IN (0, 1))
) ENGINE=InnoDB;

-- Verifikasi struktur tabel app_users
SHOW CREATE TABLE app_users;
DESCRIBE app_users;

-- Verifikasi bahwa tidak ada password plaintext yang tersimpan
-- (Jalankan kembali setelah demo/01_password_hashing_test.py --mode mysql mengisi data uji)
SELECT
  app_user_id,
  username,
  role_name,
  hash_algorithm,
  LEFT(password_hash, 35) AS hash_preview,
  CHAR_LENGTH(password_hash) AS hash_length,
  is_active,
  created_at
FROM app_users
ORDER BY app_user_id;
