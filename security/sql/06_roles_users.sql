
-- =====================================================
-- LogiTrack Database Security
-- PIC: Arif Dwi Febrianto
-- Tahap 1: RBAC Manajer Operasional
-- MySQL 8.4.9
-- =====================================================

USE logistik_db;

-- Membuat role manajer
CREATE ROLE IF NOT EXISTS 'lt_role_manager';

-- Membuat akun demonstrasi manajer
CREATE USER IF NOT EXISTS 'lt_manager_demo'@'localhost'
IDENTIFIED BY RANDOM PASSWORD
REQUIRE SSL;

-- Memberikan akses hanya ke view laporan
GRANT SELECT
ON logistik_db.v_ringkasan_pengiriman_platform
TO 'lt_role_manager';

-- Menetapkan role ke akun manajer
GRANT 'lt_role_manager'
TO 'lt_manager_demo'@'localhost';

-- Mengaktifkan role secara default
SET DEFAULT ROLE 'lt_role_manager'
TO 'lt_manager_demo'@'localhost';

-- Verifikasi konfigurasi
SHOW GRANTS FOR 'lt_role_manager';

SHOW GRANTS FOR 'lt_manager_demo'@'localhost';