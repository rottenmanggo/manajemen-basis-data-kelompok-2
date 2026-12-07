-- LogiTrack | Arif Dwi Febrianto | RBAC staf cabang, tahap baca saja
-- MySQL 8.4. Jalankan SEKALI sebagai root di database lokal pengujian.
-- Prasyarat: database 01-05, role admin dan manajer telah terpasang.
-- Pastikan JKT dan PLM tersedia, nama akun/objek baru belum ada,
-- tidak ada akun anonim/proxy untuk akun demo; periksa mandatory_roles.
-- Jangan jalankan 01-05 ulang setelah memasang FK keamanan ini.
-- Password acak hanya untuk penggunaan lokal, jangan direkam dalam bukti.
USE logistik_db;

CREATE TABLE user_branch_access (
    session_identity VARCHAR(288) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    branch_id INT NOT NULL,
    PRIMARY KEY (session_identity, branch_id),
    CONSTRAINT fk_lt_staff_branch FOREIGN KEY (branch_id)
        REFERENCES BRANCHES (branch_id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

CREATE ROLE 'lt_role_staff'@'%';
CREATE USER 'lt_staff_jkt_demo'@'localhost'
    IDENTIFIED BY RANDOM PASSWORD REQUIRE SSL;
CREATE USER 'lt_staff_plm_demo'@'localhost'
    IDENTIFIED BY RANDOM PASSWORD REQUIRE SSL;

-- Identitas sesi berdasarkan USER() untuk koneksi TCP localhost langsung.
-- Pemetaan diatur oleh DBA; tidak dapat diubah oleh staf.
-- Gunakan kode cabang, bukan ID hardcoded.
INSERT INTO user_branch_access (session_identity, branch_id)
SELECT 'lt_staff_jkt_demo@localhost', branch_id
FROM BRANCHES WHERE branch_code = 'JKT';
INSERT INTO user_branch_access (session_identity, branch_id)
SELECT 'lt_staff_plm_demo@localhost', branch_id
FROM BRANCHES WHERE branch_code = 'PLM';

-- Akun definer terpisah dan terkunci; tidak dipakai untuk login.
CREATE USER 'lt_staff_view_definer'@'localhost' ACCOUNT LOCK;
GRANT SELECT (session_identity, branch_id)
ON logistik_db.user_branch_access TO 'lt_staff_view_definer'@'localhost';
GRANT SELECT (awb, origin_branch_id, destination_branch_id,
    pickup_status_id, delivery_status_id, requested_pickup_date)
ON logistik_db.SHIPMENTS TO 'lt_staff_view_definer'@'localhost';
GRANT SELECT (branch_id, branch_code)
ON logistik_db.BRANCHES TO 'lt_staff_view_definer'@'localhost';
GRANT SELECT (pickup_status_id, status_name)
ON logistik_db.PICKUP_STATUSES TO 'lt_staff_view_definer'@'localhost';
GRANT SELECT (delivery_status_id, status_name)
ON logistik_db.DELIVERY_STATUSES TO 'lt_staff_view_definer'@'localhost';

-- Tahap awal: hanya cabang asal, tanpa alamat sensitif, tanpa izin tulis.
-- USER() = identitas sesi; CURRENT_USER() di view definer = akun definer.
-- Akun demo harus login langsung, tanpa akun anonim/proxy/shared connection.
-- Perbandingan biner memastikan identitas cocok persis; jika tidak, nol baris.
CREATE DEFINER = 'lt_staff_view_definer'@'localhost'
SQL SECURITY DEFINER VIEW v_staff_shipments AS
SELECT sh.awb, bo.branch_code AS origin_branch,
       bd.branch_code AS destination_branch,
       ps.status_name AS pickup_status,
       ds.status_name AS delivery_status,
       sh.requested_pickup_date
FROM SHIPMENTS sh
JOIN user_branch_access m ON m.branch_id = sh.origin_branch_id
JOIN BRANCHES bo ON bo.branch_id = sh.origin_branch_id
JOIN BRANCHES bd ON bd.branch_id = sh.destination_branch_id
JOIN PICKUP_STATUSES ps ON ps.pickup_status_id = sh.pickup_status_id
LEFT JOIN DELIVERY_STATUSES ds ON ds.delivery_status_id = sh.delivery_status_id
WHERE CAST(m.session_identity AS BINARY) = CAST(USER() AS BINARY);

GRANT SELECT ON logistik_db.v_staff_shipments TO 'lt_role_staff'@'%';
GRANT 'lt_role_staff'@'%' TO 'lt_staff_jkt_demo'@'localhost', 'lt_staff_plm_demo'@'localhost';
SET DEFAULT ROLE 'lt_role_staff'@'%' TO 'lt_staff_jkt_demo'@'localhost', 'lt_staff_plm_demo'@'localhost';

-- Tidak memberi SELECT/UPDATE tabel dasar, akses staging/audit/mapping,
-- atau EXECUTE sp_get_shipments_by_branch yang lama.
SELECT m.session_identity, b.branch_code
FROM user_branch_access m JOIN BRANCHES b ON b.branch_id = m.branch_id
ORDER BY m.session_identity;
SHOW GRANTS FOR 'lt_role_staff'@'%';
SHOW GRANTS FOR 'lt_staff_jkt_demo'@'localhost';
SHOW GRANTS FOR 'lt_staff_plm_demo'@'localhost';
