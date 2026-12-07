-- LogiTrack | Migrasi 08b: jalur baca staf melalui stored procedure.
-- Untuk instalasi baru SETELAH 08_staff_rbac.sql, sebelum procedure ini ada.
-- Jangan jalankan kembali pada server 8.0.46: migrasi telah diterapkan manual.
-- Nama tabel sesuai instance Windows (lower_case_table_names=1).
-- Pada server lain verifikasi nama tabel dan konfigurasi identitas terlebih dahulu.
-- Jalankan sebagai root hanya pada instance LogiTrack yang dituju.
-- Prasyarat: akun definer terkunci, pemetaan cabang benar, privilege kolom 08 lengkap.
-- Gunakan koneksi langsung lokal tanpa proxy, akun anonim atau shared service account.
-- Tidak mengubah data bisnis. CREATE/GRANT/REVOKE tidak atomik.
-- Jika ada error, berhenti dan periksa objek/GRANT aktual; jangan ulang seluruh skrip.
USE logistik_db;

CREATE DEFINER = 'lt_staff_view_definer'@'localhost'
PROCEDURE sp_staff_get_shipments(IN p_branch_code VARCHAR(5))
READS SQL DATA
SQL SECURITY DEFINER
SELECT sh.awb, bo.branch_code AS origin_branch,
       bd.branch_code AS destination_branch,
       ps.status_name AS pickup_status,
       ds.status_name AS delivery_status,
       sh.requested_pickup_date
FROM logistik_db.shipments sh
JOIN logistik_db.user_branch_access m ON m.branch_id = sh.origin_branch_id
JOIN logistik_db.branches bo ON bo.branch_id = sh.origin_branch_id
JOIN logistik_db.branches bd ON bd.branch_id = sh.destination_branch_id
JOIN logistik_db.pickup_statuses ps ON ps.pickup_status_id = sh.pickup_status_id
LEFT JOIN logistik_db.delivery_statuses ds ON ds.delivery_status_id = sh.delivery_status_id
WHERE CAST(m.session_identity AS BINARY) = CAST(USER() AS BINARY)
AND (p_branch_code IS NULL OR bo.branch_code = p_branch_code);

GRANT EXECUTE ON PROCEDURE logistik_db.sp_staff_get_shipments
TO 'lt_staff_view_definer'@'localhost';
GRANT EXECUTE ON PROCEDURE logistik_db.sp_staff_get_shipments
TO 'lt_role_staff'@'%';
-- Uji dengan kedua akun staf pada sesi terpisah sebelum pencabutan view.
-- Untuk menerapkan pencabutan akses, jalankan perintah berikut secara manual
-- sebagai root setelah uji positif dan negatif berhasil:
-- REVOKE SELECT ON logistik_db.v_staff_shipments FROM 'lt_role_staff'@'%';
-- SHOW GRANTS FOR 'lt_role_staff'@'%';
-- Pertahankan view lama hanya sebagai artefak troubleshooting, tanpa akses staf.
SHOW CREATE PROCEDURE logistik_db.sp_staff_get_shipments\G
SHOW GRANTS FOR 'lt_staff_view_definer'@'localhost';
SHOW GRANTS FOR 'lt_role_staff'@'%';
