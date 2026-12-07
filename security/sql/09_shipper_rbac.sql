-- LogiTrack | 09 RBAC Mitra/Shipper, tahap baca saja
-- MySQL 8.0.46 Windows, port 3307 (nama tabel huruf kecil).
-- Jalankan sekali sebagai root setelah preflight manual; pastikan dua shipper
-- dengan pengiriman tersedia, akun/objek belum ada, tanpa anonymous/proxy,
-- mandatory_roles kosong dan identitas langsung localhost.
-- Jangan SOURCE ulang jika ada error; DDL dan GRANT tidak atomik.
-- Pemetaan demo, bukan identitas asli. Password acak jangan discreenshot.
USE logistik_db;

CREATE TABLE user_shipper_access (
    session_identity VARCHAR(288) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    shipper_id INT NOT NULL,
    PRIMARY KEY (session_identity, shipper_id),
    CONSTRAINT fk_lt_shipper_owner FOREIGN KEY (shipper_id)
        REFERENCES shippers (shipper_id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

CREATE ROLE 'lt_role_shipper'@'%';
CREATE USER 'lt_shipper_a_demo'@'localhost' IDENTIFIED BY RANDOM PASSWORD REQUIRE SSL;
CREATE USER 'lt_shipper_b_demo'@'localhost' IDENTIFIED BY RANDOM PASSWORD REQUIRE SSL;
CREATE USER 'lt_shipper_proc_definer'@'localhost' ACCOUNT LOCK;

-- Pilih dua pemilik berbeda yang benar-benar memiliki pengiriman.
-- Urutan ID deterministik untuk snapshot data yang sama; tidak hardcode ID.
INSERT INTO user_shipper_access (session_identity, shipper_id)
SELECT 'lt_shipper_a_demo@localhost', a.shipper_id
FROM shipper_addresses a JOIN shipments s ON s.address_id = a.address_id
GROUP BY a.shipper_id ORDER BY a.shipper_id LIMIT 1;
INSERT INTO user_shipper_access (session_identity, shipper_id)
SELECT 'lt_shipper_b_demo@localhost', a.shipper_id
FROM shipper_addresses a JOIN shipments s ON s.address_id = a.address_id
GROUP BY a.shipper_id ORDER BY a.shipper_id LIMIT 1 OFFSET 1;

GRANT SELECT (session_identity, shipper_id) ON logistik_db.user_shipper_access TO 'lt_shipper_proc_definer'@'localhost';
GRANT SELECT (address_id, shipper_id) ON logistik_db.shipper_addresses TO 'lt_shipper_proc_definer'@'localhost';
GRANT SELECT (shipper_id, shipper_name) ON logistik_db.shippers TO 'lt_shipper_proc_definer'@'localhost';
GRANT SELECT (awb, address_id, pickup_status_id, delivery_status_id, requested_pickup_date) ON logistik_db.shipments TO 'lt_shipper_proc_definer'@'localhost';
GRANT SELECT (pickup_status_id, status_name) ON logistik_db.pickup_statuses TO 'lt_shipper_proc_definer'@'localhost';
GRANT SELECT (delivery_status_id, status_name) ON logistik_db.delivery_statuses TO 'lt_shipper_proc_definer'@'localhost';

CREATE DEFINER = 'lt_shipper_proc_definer'@'localhost'
PROCEDURE sp_shipper_get_shipments(IN p_awb VARCHAR(20))
READS SQL DATA
SQL SECURITY DEFINER
SELECT sh.awb, sp.shipper_id, sp.shipper_name,
       ps.status_name AS pickup_status, ds.status_name AS delivery_status,
       sh.requested_pickup_date
FROM logistik_db.shipments sh
JOIN logistik_db.shipper_addresses a ON a.address_id = sh.address_id
JOIN logistik_db.shippers sp ON sp.shipper_id = a.shipper_id
JOIN logistik_db.user_shipper_access m ON m.shipper_id = sp.shipper_id
JOIN logistik_db.pickup_statuses ps ON ps.pickup_status_id = sh.pickup_status_id
LEFT JOIN logistik_db.delivery_statuses ds ON ds.delivery_status_id = sh.delivery_status_id
WHERE CAST(m.session_identity AS BINARY) = CAST(USER() AS BINARY)
AND (p_awb IS NULL OR sh.awb = p_awb)
ORDER BY sh.awb;

GRANT EXECUTE ON PROCEDURE logistik_db.sp_shipper_get_shipments TO 'lt_shipper_proc_definer'@'localhost';
GRANT EXECUTE ON PROCEDURE logistik_db.sp_shipper_get_shipments TO 'lt_role_shipper'@'%';
GRANT 'lt_role_shipper'@'%' TO 'lt_shipper_a_demo'@'localhost', 'lt_shipper_b_demo'@'localhost';
SET DEFAULT ROLE 'lt_role_shipper'@'%' TO 'lt_shipper_a_demo'@'localhost', 'lt_shipper_b_demo'@'localhost';

-- Verifikasi: harus ada dua mapping berbeda dan jumlah > 0 per akun.
SELECT m.session_identity, sp.shipper_id, sp.shipper_name,
       COUNT(sh.awb) AS total_shipments, MIN(sh.awb) AS sample_awb
FROM user_shipper_access m JOIN shippers sp ON sp.shipper_id=m.shipper_id
JOIN shipper_addresses a ON a.shipper_id=sp.shipper_id
JOIN shipments sh ON sh.address_id=a.address_id
GROUP BY m.session_identity, sp.shipper_id, sp.shipper_name
ORDER BY m.session_identity;
SHOW GRANTS FOR 'lt_role_shipper'@'%';
