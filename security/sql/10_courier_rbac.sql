-- LogiTrack | 10 RBAC Kurir: akses baca penugasan AWB (demo)
-- Target MySQL 8.0.46 Windows port 3307, logistik_db, sampel yang sudah dimuat.
-- ROOT: verifikasi versi/port, schema, collation AWB, >=10 shipments, tidak ada
-- objek/akun bentrok, anonymous/proxy, mandatory_roles. Jangan SOURCE ulang jika gagal.
-- DDL/GRANT tidak atomik. Password acak jangan masuk screenshot/log/Git.
-- Data penugasan sintetis, bukan penugasan kurir nyata. Satu AWB satu penugasan aktif.
-- Tidak mengubah data shipments atau memberi izin tulis. Review aturan bisnis dengan tim.
USE logistik_db;

CREATE TABLE courier_assignments (
    awb VARCHAR(20) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NOT NULL,
    session_identity VARCHAR(288) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    PRIMARY KEY (awb),
    KEY idx_lt_courier_identity (session_identity, awb),
    CONSTRAINT fk_lt_courier_awb FOREIGN KEY (awb)
        REFERENCES shipments (awb) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

CREATE ROLE 'lt_role_courier'@'%';
CREATE USER 'lt_courier_a_demo'@'localhost' IDENTIFIED BY RANDOM PASSWORD REQUIRE SSL;
CREATE USER 'lt_courier_b_demo'@'localhost' IDENTIFIED BY RANDOM PASSWORD REQUIRE SSL;
CREATE USER 'lt_courier_proc_definer'@'localhost' ACCOUNT LOCK;

-- Sepuluh AWB pertama pada snapshot, dua kelompok terpisah.
-- Tidak merepresentasikan penugasan operasional aktual.
INSERT INTO courier_assignments (awb, session_identity)
SELECT awb, 'lt_courier_a_demo@localhost' FROM shipments ORDER BY awb LIMIT 5;
INSERT INTO courier_assignments (awb, session_identity)
SELECT awb, 'lt_courier_b_demo@localhost' FROM shipments ORDER BY awb LIMIT 5 OFFSET 5;

GRANT SELECT (awb, session_identity) ON logistik_db.courier_assignments TO 'lt_courier_proc_definer'@'localhost';
GRANT SELECT (awb, pickup_status_id, delivery_status_id, requested_pickup_date, destination_branch_id) ON logistik_db.shipments TO 'lt_courier_proc_definer'@'localhost';
GRANT SELECT (branch_id, branch_code) ON logistik_db.branches TO 'lt_courier_proc_definer'@'localhost';
GRANT SELECT (pickup_status_id, status_name) ON logistik_db.pickup_statuses TO 'lt_courier_proc_definer'@'localhost';
GRANT SELECT (delivery_status_id, status_name) ON logistik_db.delivery_statuses TO 'lt_courier_proc_definer'@'localhost';

CREATE DEFINER = 'lt_courier_proc_definer'@'localhost'
PROCEDURE sp_courier_get_shipments(IN p_awb VARCHAR(20))
READS SQL DATA
SQL SECURITY DEFINER
SELECT sh.awb, b.branch_code AS destination_branch,
       ps.status_name AS pickup_status, ds.status_name AS delivery_status,
       sh.requested_pickup_date
FROM logistik_db.courier_assignments ca
JOIN logistik_db.shipments sh ON sh.awb = ca.awb
JOIN logistik_db.branches b ON b.branch_id = sh.destination_branch_id
JOIN logistik_db.pickup_statuses ps ON ps.pickup_status_id = sh.pickup_status_id
LEFT JOIN logistik_db.delivery_statuses ds ON ds.delivery_status_id = sh.delivery_status_id
WHERE CAST(ca.session_identity AS BINARY) = CAST(USER() AS BINARY)
AND (p_awb IS NULL OR sh.awb = p_awb)
ORDER BY sh.awb;

GRANT EXECUTE ON PROCEDURE logistik_db.sp_courier_get_shipments TO 'lt_courier_proc_definer'@'localhost';
GRANT EXECUTE ON PROCEDURE logistik_db.sp_courier_get_shipments TO 'lt_role_courier'@'%';
GRANT 'lt_role_courier'@'%' TO 'lt_courier_a_demo'@'localhost', 'lt_courier_b_demo'@'localhost';
SET DEFAULT ROLE 'lt_role_courier'@'%' TO 'lt_courier_a_demo'@'localhost', 'lt_courier_b_demo'@'localhost';

-- Verifikasi: tepat lima AWB per akun, tidak ada AWB ganda (PK).
SELECT session_identity, COUNT(*) AS assigned_count, MIN(awb) AS sample_awb
FROM courier_assignments GROUP BY session_identity ORDER BY session_identity;
SHOW GRANTS FOR 'lt_role_courier'@'%';
