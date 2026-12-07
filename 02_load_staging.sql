-- ============================================================================
-- 02_load_staging.sql
-- Impor dataset CSV hasil deduplikasi (combined_clean.csv) ke tabel staging
-- Catatan: jalankan perintah mysql dari root direktori repositori ini
-- agar path relatif './combined_clean.csv' terbaca, dengan opsi --local-infile=1
-- ============================================================================

USE logistik_db;

-- Pastikan fitur local_infile aktif pada sisi server
SET GLOBAL local_infile = 1;

-- Kosongkan tabel staging agar skrip bersifat idempoten saat dijalankan ulang
TRUNCATE TABLE stg_shipments;

-- Impor 1.000.000 baris dari combined_clean.csv (format line ending CRLF \r\n)
LOAD DATA LOCAL INFILE './combined_clean.csv'
INTO TABLE stg_shipments
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ','
OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 LINES (
  awb,
  shipper,
  shipper_address,
  customer_platform,
  payment_method,
  origin_branch,
  destination_branch,
  destination_address,
  requested_pickup_date,
  pickup_status,
  actual_pickup_date,
  pickup_delay_days,
  inbound_origin_time,
  outbound_origin_time,
  inbound_dest_time,
  outbound_dest_time,
  delivery_status,
  source_row
);

-- Verifikasi jumlah baris staging sesuai berkas sumber (1.000.000 baris)
SELECT
  COUNT(*)            AS total_baris_staging,
  COUNT(DISTINCT awb) AS total_awb_unik
FROM stg_shipments;

-- Pratinjau 5 baris pertama di tabel staging
SELECT
  stg_id,
  awb,
  shipper,
  customer_platform,
  payment_method,
  origin_branch,
  destination_branch,
  requested_pickup_date,
  pickup_status,
  delivery_status
FROM stg_shipments
LIMIT 5;
