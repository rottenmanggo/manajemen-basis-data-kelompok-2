-- ============================================================================
-- 12_audit_logging.sql
-- LogiTrack Database Security | Bagian 3.5: Audit dan Logging (R-07)
-- DBMS: MySQL 8.0 / 8.4
-- Prasyarat: 01_ddl.sql .. 05_views_procs_triggers.sql sudah dijalankan.
--
-- Tujuan perbaikan & pengujian:
-- 1. Mengatasi temuan R-07 dari risk_analysis.md: trigger lama pada 05_views_procs_triggers.sql
--    memakai CURRENT_USER() sehingga pada trigger DEFINER akan mencatat akun definer
--    (mis. root@localhost), bukan pelaku sesi aktual (USER()).
-- 2. Menjaga 100% kompatibilitas kolom log_audit (7 kolom: audit_id, tabel, aksi,
--    awb, pengguna, waktu, keterangan) agar skrip 07_admin_rbac.sql tetap valid.
-- 3. Menambahkan audit untuk INSERT dan DELETE pada tabel SHIPMENTS.
-- ============================================================================

USE logistik_db;

-- ----------------------------------------------------------------------------
-- 1. Perbaikan Trigger UPDATE delivery_status_id (gunakan USER() sebagai pelaku)
-- ----------------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_audit_shipments_delivery_status;

DELIMITER //
CREATE TRIGGER trg_audit_shipments_delivery_status
AFTER UPDATE ON SHIPMENTS
FOR EACH ROW
BEGIN
  IF NOT (OLD.delivery_status_id <=> NEW.delivery_status_id) THEN
    INSERT INTO log_audit (tabel, aksi, awb, pengguna, keterangan)
    VALUES (
      'SHIPMENTS',
      'UPDATE',
      NEW.awb,
      USER(),
      CONCAT(
        'delivery_status_id berubah dari ',
        COALESCE(CAST(OLD.delivery_status_id AS CHAR), 'NULL'),
        ' menjadi ',
        COALESCE(CAST(NEW.delivery_status_id AS CHAR), 'NULL'),
        ' | effective_definer=',
        CURRENT_USER()
      )
    );
  END IF;
END //
DELIMITER ;

-- ----------------------------------------------------------------------------
-- 2. Trigger Audit INSERT dan DELETE pada SHIPMENTS
-- ----------------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_audit_shipments_insert;
DROP TRIGGER IF EXISTS trg_audit_shipments_delete;

DELIMITER //
CREATE TRIGGER trg_audit_shipments_insert
AFTER INSERT ON SHIPMENTS
FOR EACH ROW
BEGIN
  INSERT INTO log_audit (tabel, aksi, awb, pengguna, keterangan)
  VALUES (
    'SHIPMENTS',
    'INSERT',
    NEW.awb,
    USER(),
    CONCAT(
      'Pengiriman baru ditambahkan; origin_branch_id=',
      NEW.origin_branch_id,
      ', dest_branch_id=',
      NEW.destination_branch_id,
      ', pickup_status_id=',
      NEW.pickup_status_id,
      ' | effective_definer=',
      CURRENT_USER()
    )
  );
END //
DELIMITER ;

DELIMITER //
CREATE TRIGGER trg_audit_shipments_delete
AFTER DELETE ON SHIPMENTS
FOR EACH ROW
BEGIN
  INSERT INTO log_audit (tabel, aksi, awb, pengguna, keterangan)
  VALUES (
    'SHIPMENTS',
    'DELETE',
    OLD.awb,
    USER(),
    CONCAT(
      'Data pengiriman dihapus; delivery_status_id_terakhir=',
      COALESCE(CAST(OLD.delivery_status_id AS CHAR), 'NULL'),
      ' | effective_definer=',
      CURRENT_USER()
    )
  );
END //
DELIMITER ;

-- ----------------------------------------------------------------------------
-- AUD-01: Verifikasi seluruh trigger aktif pada tabel SHIPMENTS
-- ----------------------------------------------------------------------------
SHOW TRIGGERS LIKE 'SHIPMENTS';
SHOW CREATE TRIGGER trg_audit_shipments_delivery_status;
SHOW CREATE TRIGGER trg_audit_shipments_insert;
SHOW CREATE TRIGGER trg_audit_shipments_delete;

-- ----------------------------------------------------------------------------
-- AUD-02 & AUD-03: Uji Positif (INSERT -> UPDATE COMMIT -> ROLLBACK -> DELETE)
-- Menggunakan AWB uji terisolasi 'AWB9999998'
-- ----------------------------------------------------------------------------
DELETE FROM SHIPMENTS WHERE awb = 'AWB9999998';

START TRANSACTION;
INSERT INTO SHIPMENTS (
  awb,
  address_id,
  platform_id,
  payment_method_id,
  origin_branch_id,
  destination_branch_id,
  pickup_status_id,
  delivery_status_id,
  destination_address,
  requested_pickup_date,
  actual_pickup_date,
  pickup_delay_days
)
VALUES (
  'AWB9999998',
  1,
  (SELECT platform_id FROM PLATFORMS ORDER BY platform_id LIMIT 1),
  (SELECT payment_method_id FROM PAYMENT_METHODS ORDER BY payment_method_id LIMIT 1),
  (SELECT branch_id FROM BRANCHES WHERE branch_code = 'JKT'),
  (SELECT branch_id FROM BRANCHES WHERE branch_code = 'JOG'),
  (SELECT pickup_status_id FROM PICKUP_STATUSES ORDER BY pickup_status_id LIMIT 1),
  NULL,
  'Jl. Pengujian Audit Log No. 8, Yogyakarta',
  '2025-12-01',
  '2025-12-01',
  0
);

UPDATE SHIPMENTS
SET delivery_status_id = (
  SELECT delivery_status_id FROM DELIVERY_STATUSES WHERE status_name = 'diterima'
)
WHERE awb = 'AWB9999998';
COMMIT;

-- AUD-04: Uji ROLLBACK - perubahan dan log auditnya harus ikut dibatalkan (Atomicity)
START TRANSACTION;
UPDATE SHIPMENTS
SET delivery_status_id = (
  SELECT delivery_status_id FROM DELIVERY_STATUSES WHERE status_name = 'barang hilang'
)
WHERE awb = 'AWB9999998';
ROLLBACK;

-- Bersihkan baris uji dari SHIPMENTS (memicu trg_audit_shipments_delete)
DELETE FROM SHIPMENTS WHERE awb = 'AWB9999998';

-- Verifikasi jejak audit untuk AWB9999998:
-- Harus muncul tepat 3 baris (INSERT, UPDATE dari NULL ke diterima, DELETE),
-- TANPA entri dari transaksi UPDATE yang di-ROLLBACK.
SELECT
  audit_id,
  tabel,
  aksi,
  awb,
  pengguna,
  waktu,
  keterangan
FROM log_audit
WHERE awb = 'AWB9999998'
ORDER BY audit_id ASC;

-- ----------------------------------------------------------------------------
-- AUD-05: Pemeriksaan status logging bawaan MySQL Server
-- ----------------------------------------------------------------------------
SHOW VARIABLES LIKE 'log_error';
SHOW VARIABLES LIKE 'general_log';
SHOW VARIABLES LIKE 'slow_query_log';
SHOW VARIABLES LIKE 'log_bin';

-- ----------------------------------------------------------------------------
-- AUD-06 (UJI NEGATIF - JALANKAN SEBAGAI AKUN NON-DBA: lt_admin_demo / lt_manager_demo):
-- Akun operasional tidak boleh memodifikasi atau menghapus jejak audit.
-- Ekspektasi: ERROR 1142 (42000): UPDATE/DELETE command denied.
-- ----------------------------------------------------------------------------
-- UPDATE log_audit SET aksi = 'TAMPERED' WHERE 1 = 0;
-- DELETE FROM log_audit WHERE 1 = 0;
