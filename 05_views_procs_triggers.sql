-- ============================================================================
-- 05_views_procs_triggers.sql
-- Implementasi View, Stored Procedure, Trigger Audit, dan Transaksi (ACID)
-- Memenuhi kebutuhan Bab 3.5 dan kontrol akses laporan Manajer Operasional
-- ============================================================================

USE logistik_db;

-- ----------------------------------------------------------------------------
-- 1. VIEW: Ringkasan Pengiriman per Platform, Metode Bayar, dan Status
--    Fungsi: Menyediakan tampilan agregat untuk role Manajer Operasional
--    tanpa memberi akses langsung ke data detail alamat/pengiriman mentah.
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_ringkasan_pengiriman_platform AS
SELECT
  pl.platform_name AS platform,
  pm.payment_method_name AS metode_pembayaran,
  COALESCE(ds.status_name, 'Belum Tercatat (NULL)') AS status_pengiriman,
  COUNT(*) AS total_pengiriman,
  ROUND(AVG(sh.pickup_delay_days), 2) AS rata_rata_delay_hari
FROM SHIPMENTS sh
INNER JOIN PLATFORMS pl        ON sh.platform_id = pl.platform_id
INNER JOIN PAYMENT_METHODS pm  ON sh.payment_method_id = pm.payment_method_id
LEFT JOIN DELIVERY_STATUSES ds ON sh.delivery_status_id = ds.delivery_status_id
GROUP BY
  pl.platform_name,
  pm.payment_method_name,
  COALESCE(ds.status_name, 'Belum Tercatat (NULL)');

-- Pengujian VIEW
SELECT *
FROM v_ringkasan_pengiriman_platform
ORDER BY total_pengiriman DESC
LIMIT 15;

-- ----------------------------------------------------------------------------
-- 2. STORED PROCEDURE: sp_get_shipments_by_branch
--    Fungsi: Mengambil daftar pengiriman dari cabang asal tertentu berdasarkan
--    parameter kode cabang (p_branch_code) dan batas baris (p_limit).
-- ----------------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_get_shipments_by_branch;

DELIMITER //
CREATE PROCEDURE sp_get_shipments_by_branch(
  IN p_branch_code VARCHAR(5),
  IN p_limit INT
)
BEGIN
  SELECT
    sh.awb,
    sp.shipper_name,
    pl.platform_name,
    bo.branch_code AS origin_branch,
    bd.branch_code AS destination_branch,
    ps.status_name AS pickup_status,
    COALESCE(ds.status_name, 'Belum Tercatat (NULL)') AS delivery_status,
    sh.requested_pickup_date,
    sh.pickup_delay_days
  FROM SHIPMENTS sh
  INNER JOIN SHIPPER_ADDRESSES sa ON sh.address_id = sa.address_id
  INNER JOIN SHIPPERS sp          ON sa.shipper_id = sp.shipper_id
  INNER JOIN PLATFORMS pl         ON sh.platform_id = pl.platform_id
  INNER JOIN BRANCHES bo          ON sh.origin_branch_id = bo.branch_id
  INNER JOIN BRANCHES bd          ON sh.destination_branch_id = bd.branch_id
  INNER JOIN PICKUP_STATUSES ps   ON sh.pickup_status_id = ps.pickup_status_id
  LEFT JOIN DELIVERY_STATUSES ds  ON sh.delivery_status_id = ds.delivery_status_id
  WHERE bo.branch_code = p_branch_code
  ORDER BY sh.requested_pickup_date DESC, sh.awb ASC
  LIMIT p_limit;
END //
DELIMITER ;

-- Pengujian STORED PROCEDURE (cabang asal JKT, 10 baris terbaru)
CALL sp_get_shipments_by_branch('JKT', 10);

-- ----------------------------------------------------------------------------
-- 3. TABEL AUDIT & TRIGGER: trg_audit_shipments_delivery_status
--    Fungsi: Mencatat setiap perubahan kolom delivery_status_id pada SHIPMENTS
--    secara otomatis ke tabel log_audit sebagai jejak audit operasional.
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS log_audit (
  audit_id   BIGINT AUTO_INCREMENT PRIMARY KEY,
  tabel      VARCHAR(50) NOT NULL,
  aksi       VARCHAR(20) NOT NULL,
  awb        VARCHAR(20) NOT NULL,
  pengguna   VARCHAR(100) NOT NULL,
  waktu      TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  keterangan TEXT NOT NULL
) ENGINE=InnoDB;

DROP TRIGGER IF EXISTS trg_audit_shipments_delivery_status;

DELIMITER //
CREATE TRIGGER trg_audit_shipments_delivery_status
AFTER UPDATE ON SHIPMENTS
FOR EACH ROW
BEGIN
  -- Gunakan operator null-safe <=> agar transisi NULL -> status tetap tercatat
  IF NOT (OLD.delivery_status_id <=> NEW.delivery_status_id) THEN
    INSERT INTO log_audit (tabel, aksi, awb, pengguna, keterangan)
    VALUES (
      'SHIPMENTS',
      'UPDATE',
      NEW.awb,
      CURRENT_USER(),
      CONCAT(
        'delivery_status_id berubah dari ',
        COALESCE(CAST(OLD.delivery_status_id AS CHAR), 'NULL'),
        ' menjadi ',
        COALESCE(CAST(NEW.delivery_status_id AS CHAR), 'NULL')
      )
    );
  END IF;
END //
DELIMITER ;

-- ----------------------------------------------------------------------------
-- 4. DEMONSTRASI TRANSAKSI & PENERAPAN SIFAT ACID
--    Penjelasan properti ACID pada blok transaksi di bawah:
--    - Atomicity   : INSERT/UPDATE pengiriman dan pencatatan log_audit oleh
--                    trigger diproses sebagai satu unit kerja tak terpisahkan.
--                    Pada Skenario A (COMMIT), seluruh perubahan tersimpan;
--                    pada Skenario B (ROLLBACK), seluruh perubahan & log audit
--                    yang dipicu trigger ikut dibatalkan penuh.
--    - Consistency : Setiap operasi di dalam transaksi tetap mematuhi seluruh
--                    constraint PK, FK, NOT NULL, dan CHECK (pickup_delay >= 0).
--    - Isolation   : Perubahan status sebelum COMMIT tidak terlihat oleh sesi
--                    lain pada tingkat isolasi default InnoDB (REPEATABLE READ).
--    - Durability  : Setelah COMMIT berhasil, perubahan data dan entri audit
--                    tersimpan permanen di disk meskipun terjadi kegagalan sistem.
-- ----------------------------------------------------------------------------

-- Pastikan data uji AWB9999999 bersih jika skrip dijalankan ulang
DELETE FROM SHIPMENTS WHERE awb = 'AWB9999999';

-- Skenario A: Transaksi berhasil dan disimpan permanen (COMMIT)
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
  pickup_delay_days,
  inbound_origin_time,
  outbound_origin_time,
  inbound_dest_time,
  outbound_dest_time
)
VALUES (
  'AWB9999999',
  1,
  (SELECT platform_id FROM PLATFORMS WHERE platform_name = 'Tokopedia'),
  (SELECT payment_method_id FROM PAYMENT_METHODS WHERE payment_method_name = 'Non-COD'),
  (SELECT branch_id FROM BRANCHES WHERE branch_code = 'JKT'),
  (SELECT branch_id FROM BRANCHES WHERE branch_code = 'JOG'),
  (SELECT pickup_status_id FROM PICKUP_STATUSES WHERE status_name = 'picked'),
  NULL,
  'Jl. Uji Transaksi ACID No. 10, Yogyakarta',
  '2025-12-01',
  '2025-12-01',
  0,
  '2025-12-01 10:00:00',
  '2025-12-01 15:00:00',
  '2025-12-02 09:00:00',
  NULL
);

-- Update status ke 'diterima' (otomatis memicu trg_audit_shipments_delivery_status)
UPDATE SHIPMENTS
SET
  delivery_status_id = (SELECT delivery_status_id FROM DELIVERY_STATUSES WHERE status_name = 'diterima'),
  outbound_dest_time = '2025-12-02 14:30:00'
WHERE awb = 'AWB9999999';

COMMIT;

-- Verifikasi hasil Skenario A (status berubah menjadi 'diterima' & log_audit tercatat)
SELECT
  sh.awb,
  ds.status_name AS status_setelah_commit,
  sh.outbound_dest_time
FROM SHIPMENTS sh
LEFT JOIN DELIVERY_STATUSES ds ON sh.delivery_status_id = ds.delivery_status_id
WHERE sh.awb = 'AWB9999999';

-- Skenario B: Simulasi kesalahan pembaruan status yang dibatalkan (ROLLBACK)
START TRANSACTION;

UPDATE SHIPMENTS
SET delivery_status_id = (
  SELECT delivery_status_id FROM DELIVERY_STATUSES WHERE status_name = 'barang hilang'
)
WHERE awb = 'AWB9999999';

-- Batalkan seluruh perubahan dalam transaksi ini (termasuk trigger log_audit)
ROLLBACK;

-- Verifikasi hasil Skenario B:
-- 1) Status AWB9999999 tetap 'diterima' (bukan 'barang hilang')
-- 2) log_audit hanya mencatat 1 baris dari Skenario A (yang COMMIT),
--    tidak ada baris dari Skenario B yang di-ROLLBACK.
SELECT
  sh.awb,
  ds.status_name AS status_setelah_rollback
FROM SHIPMENTS sh
LEFT JOIN DELIVERY_STATUSES ds ON sh.delivery_status_id = ds.delivery_status_id
WHERE sh.awb = 'AWB9999999';

SELECT
  audit_id,
  tabel,
  aksi,
  awb,
  pengguna,
  waktu,
  keterangan
FROM log_audit
WHERE awb = 'AWB9999999'
ORDER BY audit_id DESC
LIMIT 5;

-- Bersihkan baris uji AWB9999999 dari SHIPMENTS agar jumlah baris SHIPMENTS
-- tetap tepat 1.000.000 sesuai dataset bersih (catatan log_audit tetap disimpan)
DELETE FROM SHIPMENTS WHERE awb = 'AWB9999999';

SELECT COUNT(*) AS total_baris_shipments_akhir FROM SHIPMENTS;
