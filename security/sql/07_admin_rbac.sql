-- LogiTrack | Arif Dwi Febrianto | RBAC admin operasional (tahap awal)
-- MySQL 8.4 | Jalankan sebagai root di instance lokal pengujian.
-- Prasyarat: 01-05 sudah dijalankan; role/akun admin berikut belum ada.
-- Jangan jalankan ulang jika akun/role sudah ada. Jangan rekam password acak.
-- Desain sementara: baca data operasional tanpa alamat, kelola master platform,
-- baca audit saja. Hak lain menunggu persetujuan aturan bisnis.
USE logistik_db;

CREATE ROLE 'lt_role_admin'@'%';

-- Akun demo hanya localhost, wajib TLS.
CREATE USER 'lt_admin_demo'@'localhost'
    IDENTIFIED BY RANDOM PASSWORD
    REQUIRE SSL;

-- Master dan referensi: status hanya dibaca, bukan dimodifikasi.
GRANT SELECT ON logistik_db.branches TO 'lt_role_admin'@'%';
GRANT SELECT ON logistik_db.shippers TO 'lt_role_admin'@'%';
GRANT SELECT ON logistik_db.payment_methods TO 'lt_role_admin'@'%';
GRANT SELECT ON logistik_db.pickup_statuses TO 'lt_role_admin'@'%';
GRANT SELECT ON logistik_db.delivery_statuses TO 'lt_role_admin'@'%';
GRANT SELECT, INSERT (platform_name), UPDATE (platform_name)
ON logistik_db.platforms TO 'lt_role_admin'@'%';

-- Detail pengiriman tanpa alamat plaintext; dapat diperluas setelah review.
GRANT SELECT (awb, address_id, platform_id, payment_method_id,
    origin_branch_id, destination_branch_id, pickup_status_id,
    delivery_status_id, requested_pickup_date, actual_pickup_date,
    pickup_delay_days, inbound_origin_time, outbound_origin_time,
    inbound_dest_time, outbound_dest_time)
ON logistik_db.shipments TO 'lt_role_admin'@'%';
GRANT SELECT (address_id, shipper_id)
ON logistik_db.shipper_addresses TO 'lt_role_admin'@'%';

GRANT SELECT ON logistik_db.v_ringkasan_pengiriman_platform TO 'lt_role_admin'@'%';
GRANT SELECT ON logistik_db.log_audit TO 'lt_role_admin'@'%';

-- Tidak ada GRANT pada staging, DDL, pengelolaan user, perubahan status,
-- penghapusan shipment, atau perubahan audit. Tidak ada GRANT OPTION.
GRANT 'lt_role_admin'@'%' TO 'lt_admin_demo'@'localhost';
SET DEFAULT ROLE 'lt_role_admin'@'%' TO 'lt_admin_demo'@'localhost';

SHOW GRANTS FOR 'lt_role_admin'@'%';
SHOW GRANTS FOR 'lt_admin_demo'@'localhost' USING 'lt_role_admin'@'%';
