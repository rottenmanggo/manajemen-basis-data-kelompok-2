
USE logistik_db;

-- 1. Informasi server
SELECT VERSION() AS mysql_version;

-- 2. Identitas pengguna aktif
SELECT
    USER() AS session_user,
    CURRENT_USER() AS authenticated_user,
    CURRENT_ROLE() AS active_roles;

-- 3. Daftar akun dan role server
SELECT
    User,
    Host,
    plugin,
    account_locked,
    ssl_type
FROM mysql.user
ORDER BY User, Host;

-- 4. Pemetaan role ke akun
SELECT
    FROM_USER AS role_name,
    FROM_HOST AS role_host,
    TO_USER AS username,
    TO_HOST AS user_host
FROM mysql.role_edges;

-- 5. Hak akses administrator
SHOW GRANTS;

-- 6. Pemeriksaan konfigurasi keamanan
SHOW VARIABLES LIKE 'local_infile';
SHOW VARIABLES LIKE 'require_secure_transport';
SHOW VARIABLES LIKE 'tls_version';

-- 7. Pemeriksaan koneksi terenkripsi
SHOW SESSION STATUS LIKE 'Ssl_version';
SHOW SESSION STATUS LIKE 'Ssl_cipher';

-- 8. Struktur view laporan
SHOW CREATE VIEW v_ringkasan_pengiriman_platform;

-- 9. Struktur procedure cabang
SHOW CREATE PROCEDURE sp_get_shipments_by_branch;

-- 10. Struktur audit trigger
SHOW CREATE TRIGGER trg_audit_shipments_delivery_status;

-- 11. Struktur tabel audit
SHOW CREATE TABLE log_audit;

-- 12. Jumlah data pengujian
SELECT COUNT(*) AS total_shipments
FROM shipments;

-- 13. Daftar cabang
SELECT branch_id, branch_code
FROM branches
ORDER BY branch_id;

-- 14. Daftar shipper
SELECT shipper_id, shipper_name
FROM shippers
ORDER BY shipper_id;

-- 15. Daftar status pengiriman
SELECT delivery_status_id, status_name
FROM delivery_statuses
ORDER BY delivery_status_id;

-- 16. Pemeriksaan konfigurasi nama tabel
SHOW VARIABLES LIKE 'lower_case_table_names';