-- LogiTrack: demo autentikasi terisolasi, ROOT, MySQL 8.0.46 port 3307.
-- Preflight: schema dan akun belum ada. Jangan jalankan ulang jika gagal.
-- Simpan password acak secara privat; jangan screenshot output CREATE USER.
CREATE DATABASE logitrack_security_demo CHARACTER SET utf8mb4 COLLATE utf8mb4_bin;
CREATE TABLE logitrack_security_demo.app_users (
    user_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    username VARCHAR(100) NOT NULL UNIQUE,
    password_hash VARCHAR(255) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;
CREATE USER 'lt_auth_demo'@'localhost' IDENTIFIED BY RANDOM PASSWORD REQUIRE SSL;
GRANT SELECT (username, password_hash), INSERT (username, password_hash)
ON logitrack_security_demo.app_users TO 'lt_auth_demo'@'localhost';
SHOW GRANTS FOR 'lt_auth_demo'@'localhost';
