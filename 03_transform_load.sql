-- ============================================================================
-- 03_transform_load.sql
-- Pembersihan data di staging, pengisian tabel ternormalisasi (induk -> anak),
-- dan rekonsiliasi integritas data
-- ============================================================================

USE logistik_db;

SET SQL_SAFE_UPDATES = 0;

-- ----------------------------------------------------------------------------
-- 1. Pembersihan Data (Data Cleaning) pada stg_shipments
-- ----------------------------------------------------------------------------
-- Standardisasi spasi dan konversi nilai kosong / 'N/A' pada delivery_status
-- menjadi NULL sesuai temuan profiling Bab 2.2
UPDATE stg_shipments
SET
  awb                   = TRIM(awb),
  shipper               = TRIM(shipper),
  shipper_address       = TRIM(shipper_address),
  customer_platform     = TRIM(customer_platform),
  payment_method        = TRIM(payment_method),
  origin_branch         = TRIM(origin_branch),
  destination_branch    = TRIM(destination_branch),
  destination_address   = TRIM(destination_address),
  requested_pickup_date = NULLIF(TRIM(requested_pickup_date), ''),
  pickup_status         = TRIM(pickup_status),
  actual_pickup_date    = NULLIF(TRIM(actual_pickup_date), ''),
  pickup_delay_days     = NULLIF(TRIM(pickup_delay_days), ''),
  inbound_origin_time   = NULLIF(TRIM(inbound_origin_time), ''),
  outbound_origin_time  = NULLIF(TRIM(outbound_origin_time), ''),
  inbound_dest_time     = NULLIF(TRIM(inbound_dest_time), ''),
  outbound_dest_time    = NULLIF(TRIM(outbound_dest_time), ''),
  delivery_status       = CASE
                            WHEN TRIM(delivery_status) = '' THEN NULL
                            WHEN UPPER(TRIM(delivery_status)) = 'N/A' THEN NULL
                            ELSE TRIM(delivery_status)
                          END;

-- Pengaman deduplikasi AWB (jika sumber memuat snapshot ganda per AWB,
-- pertahankan baris terakhir berdasarkan stg_id terbesar)
DELETE s
FROM stg_shipments s
INNER JOIN (
  SELECT awb, MAX(stg_id) AS keep_id
  FROM stg_shipments
  GROUP BY awb
  HAVING COUNT(*) > 1
) dup
  ON s.awb = dup.awb
 AND s.stg_id < dup.keep_id;

-- ----------------------------------------------------------------------------
-- 2. Reset Tabel Target (agar skrip idempoten bila dijalankan ulang)
-- ----------------------------------------------------------------------------
SET FOREIGN_KEY_CHECKS = 0;
TRUNCATE TABLE SHIPMENTS;
TRUNCATE TABLE SHIPPER_ADDRESSES;
TRUNCATE TABLE DELIVERY_STATUSES;
TRUNCATE TABLE PICKUP_STATUSES;
TRUNCATE TABLE PAYMENT_METHODS;
TRUNCATE TABLE BRANCHES;
TRUNCATE TABLE PLATFORMS;
TRUNCATE TABLE SHIPPERS;
SET FOREIGN_KEY_CHECKS = 1;

-- ----------------------------------------------------------------------------
-- 3. Pengisian Tabel Master Independen (6 Tabel Induk)
-- ----------------------------------------------------------------------------
INSERT INTO SHIPPERS (shipper_name)
SELECT DISTINCT shipper
FROM stg_shipments
WHERE shipper IS NOT NULL AND shipper <> ''
ORDER BY shipper;

INSERT INTO PLATFORMS (platform_name)
SELECT DISTINCT customer_platform
FROM stg_shipments
WHERE customer_platform IS NOT NULL AND customer_platform <> ''
ORDER BY customer_platform;

INSERT INTO BRANCHES (branch_code)
SELECT branch_code
FROM (
  SELECT DISTINCT origin_branch AS branch_code
  FROM stg_shipments
  WHERE origin_branch IS NOT NULL AND origin_branch <> ''
  UNION
  SELECT DISTINCT destination_branch AS branch_code
  FROM stg_shipments
  WHERE destination_branch IS NOT NULL AND destination_branch <> ''
) AS semua_cabang
ORDER BY branch_code;

INSERT INTO PAYMENT_METHODS (payment_method_name)
SELECT DISTINCT payment_method
FROM stg_shipments
WHERE payment_method IS NOT NULL AND payment_method <> ''
ORDER BY payment_method;

INSERT INTO PICKUP_STATUSES (status_name)
SELECT DISTINCT pickup_status
FROM stg_shipments
WHERE pickup_status IS NOT NULL AND pickup_status <> ''
ORDER BY pickup_status;

INSERT INTO DELIVERY_STATUSES (status_name)
SELECT DISTINCT delivery_status
FROM stg_shipments
WHERE delivery_status IS NOT NULL
ORDER BY delivery_status;

-- ----------------------------------------------------------------------------
-- 4. Pengisian Tabel Master Bertingkat (SHIPPER_ADDRESSES)
-- ----------------------------------------------------------------------------
INSERT INTO SHIPPER_ADDRESSES (shipper_id, shipper_address)
SELECT DISTINCT
  sp.shipper_id,
  s.shipper_address
FROM stg_shipments s
INNER JOIN SHIPPERS sp
  ON sp.shipper_name = s.shipper
WHERE s.shipper_address IS NOT NULL AND s.shipper_address <> ''
ORDER BY sp.shipper_id, s.shipper_address;

-- ----------------------------------------------------------------------------
-- 5. Pengisian Tabel Transaksi Utama (SHIPMENTS)
-- ----------------------------------------------------------------------------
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
SELECT
  s.awb,
  sa.address_id,
  p.platform_id,
  pm.payment_method_id,
  bo.branch_id,
  bd.branch_id,
  ps.pickup_status_id,
  ds.delivery_status_id,
  s.destination_address,
  STR_TO_DATE(s.requested_pickup_date, '%Y-%m-%d'),
  CASE
    WHEN s.actual_pickup_date IS NULL THEN NULL
    ELSE STR_TO_DATE(s.actual_pickup_date, '%Y-%m-%d')
  END,
  CASE
    WHEN s.pickup_delay_days IS NULL THEN NULL
    ELSE CAST(CAST(s.pickup_delay_days AS DECIMAL(10, 2)) AS SIGNED)
  END,
  CASE
    WHEN s.inbound_origin_time IS NULL THEN NULL
    ELSE CAST(LEFT(s.inbound_origin_time, 19) AS DATETIME)
  END,
  CASE
    WHEN s.outbound_origin_time IS NULL THEN NULL
    ELSE CAST(LEFT(s.outbound_origin_time, 19) AS DATETIME)
  END,
  CASE
    WHEN s.inbound_dest_time IS NULL THEN NULL
    ELSE CAST(LEFT(s.inbound_dest_time, 19) AS DATETIME)
  END,
  CASE
    WHEN s.outbound_dest_time IS NULL THEN NULL
    ELSE CAST(LEFT(s.outbound_dest_time, 19) AS DATETIME)
  END
FROM stg_shipments s
INNER JOIN SHIPPERS sp
  ON sp.shipper_name = s.shipper
INNER JOIN SHIPPER_ADDRESSES sa
  ON sa.shipper_id = sp.shipper_id
 AND sa.shipper_address = s.shipper_address
INNER JOIN PLATFORMS p
  ON p.platform_name = s.customer_platform
INNER JOIN PAYMENT_METHODS pm
  ON pm.payment_method_name = s.payment_method
INNER JOIN BRANCHES bo
  ON bo.branch_code = s.origin_branch
INNER JOIN BRANCHES bd
  ON bd.branch_code = s.destination_branch
INNER JOIN PICKUP_STATUSES ps
  ON ps.status_name = s.pickup_status
LEFT JOIN DELIVERY_STATUSES ds
  ON ds.status_name = s.delivery_status;

-- Perbarui statistik tabel agar optimizer akurat
ANALYZE TABLE
  SHIPPERS,
  SHIPPER_ADDRESSES,
  PLATFORMS,
  BRANCHES,
  PAYMENT_METHODS,
  PICKUP_STATUSES,
  DELIVERY_STATUSES,
  SHIPMENTS;

-- ----------------------------------------------------------------------------
-- 6. Rekonsiliasi Data (Staging vs 8 Tabel Hasil Normalisasi)
-- ----------------------------------------------------------------------------
-- 6a. Perbandingan jumlah baris setiap tabel
SELECT 'stg_shipments (total)'     AS nama_tabel, COUNT(*) AS jumlah_baris FROM stg_shipments
UNION ALL
SELECT 'stg_shipments (AWB unik)',  COUNT(DISTINCT awb) FROM stg_shipments
UNION ALL
SELECT 'SHIPPERS',                  COUNT(*) FROM SHIPPERS
UNION ALL
SELECT 'SHIPPER_ADDRESSES',         COUNT(*) FROM SHIPPER_ADDRESSES
UNION ALL
SELECT 'PLATFORMS',                 COUNT(*) FROM PLATFORMS
UNION ALL
SELECT 'BRANCHES',                  COUNT(*) FROM BRANCHES
UNION ALL
SELECT 'PAYMENT_METHODS',           COUNT(*) FROM PAYMENT_METHODS
UNION ALL
SELECT 'PICKUP_STATUSES',           COUNT(*) FROM PICKUP_STATUSES
UNION ALL
SELECT 'DELIVERY_STATUSES',         COUNT(*) FROM DELIVERY_STATUSES
UNION ALL
SELECT 'SHIPMENTS',                 COUNT(*) FROM SHIPMENTS;

-- 6b. Rekonsiliasi nilai NULL (delivery_status dan 4 kolom waktu pelacakan)
SELECT
  (SELECT COUNT(*) FROM stg_shipments WHERE delivery_status IS NULL)      AS stg_delivery_null,
  (SELECT COUNT(*) FROM SHIPMENTS     WHERE delivery_status_id IS NULL)   AS final_delivery_null,
  (SELECT COUNT(*) FROM SHIPMENTS     WHERE inbound_origin_time IS NULL)  AS final_inbound_origin_null,
  (SELECT COUNT(*) FROM SHIPMENTS     WHERE outbound_origin_time IS NULL) AS final_outbound_origin_null,
  (SELECT COUNT(*) FROM SHIPMENTS     WHERE inbound_dest_time IS NULL)    AS final_inbound_dest_null,
  (SELECT COUNT(*) FROM SHIPMENTS     WHERE outbound_dest_time IS NULL)   AS final_outbound_dest_null;

-- 6c. Verifikasi integritas referensial (seluruh nilai harus 0 / tidak ada orphan row)
SELECT
  (SELECT COUNT(*) FROM SHIPPER_ADDRESSES sa
   LEFT JOIN SHIPPERS sp ON sa.shipper_id = sp.shipper_id
   WHERE sp.shipper_id IS NULL) AS orphan_shipper_addr,
  (SELECT COUNT(*) FROM SHIPMENTS sh
   LEFT JOIN SHIPPER_ADDRESSES sa ON sh.address_id = sa.address_id
   WHERE sa.address_id IS NULL) AS orphan_address,
  (SELECT COUNT(*) FROM SHIPMENTS sh
   LEFT JOIN PLATFORMS p ON sh.platform_id = p.platform_id
   WHERE p.platform_id IS NULL) AS orphan_platform,
  (SELECT COUNT(*) FROM SHIPMENTS sh
   LEFT JOIN PAYMENT_METHODS pm ON sh.payment_method_id = pm.payment_method_id
   WHERE pm.payment_method_id IS NULL) AS orphan_payment,
  (SELECT COUNT(*) FROM SHIPMENTS sh
   LEFT JOIN BRANCHES bo ON sh.origin_branch_id = bo.branch_id
   WHERE bo.branch_id IS NULL) AS orphan_origin_branch,
  (SELECT COUNT(*) FROM SHIPMENTS sh
   LEFT JOIN BRANCHES bd ON sh.destination_branch_id = bd.branch_id
   WHERE bd.branch_id IS NULL) AS orphan_dest_branch,
  (SELECT COUNT(*) FROM SHIPMENTS sh
   LEFT JOIN PICKUP_STATUSES ps ON sh.pickup_status_id = ps.pickup_status_id
   WHERE ps.pickup_status_id IS NULL) AS orphan_pickup_status,
  (SELECT COUNT(*) FROM SHIPMENTS sh
   LEFT JOIN DELIVERY_STATUSES ds ON sh.delivery_status_id = ds.delivery_status_id
   WHERE sh.delivery_status_id IS NOT NULL AND ds.delivery_status_id IS NULL) AS orphan_delivery_status;
