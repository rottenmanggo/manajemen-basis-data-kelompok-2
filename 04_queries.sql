-- ============================================================================
-- 04_queries.sql
-- 12 Query Pemenuhan Kebutuhan Informasi Operasional & Analitik Logistik
-- Mencakup: SELECT/WHERE/ORDER BY, INNER/LEFT JOIN, GROUP BY/HAVING/Agregat,
-- serta Subquery (sesuai kebutuhan K-01 s.d. K-05 pada Bab 2.4)
-- ============================================================================

USE logistik_db;

-- ----------------------------------------------------------------------------
-- Query 1
-- (a) Kebutuhan Informasi: Daftar 10 pengiriman dengan keterlambatan pickup
--     tinggi (pickup_delay_days >= 3 hari) paling mutakhir untuk evaluasi SLA
--     penjemputan (K-01).
-- (b) Teknik SQL: SELECT, WHERE, ORDER BY, LIMIT.
-- ----------------------------------------------------------------------------
SELECT
  awb,
  requested_pickup_date,
  actual_pickup_date,
  pickup_delay_days,
  destination_address
FROM SHIPMENTS
WHERE pickup_delay_days >= 3
ORDER BY pickup_delay_days DESC, requested_pickup_date DESC, awb ASC
LIMIT 10;

-- ----------------------------------------------------------------------------
-- Query 2
-- (a) Kebutuhan Informasi: Daftar 10 pengiriman terlama yang belum memiliki
--     status akhir pengiriman (delivery_status_id IS NULL) untuk ditindaklanjuti
--     tim operasional (K-01).
-- (b) Teknik SQL: SELECT, WHERE (IS NULL), ORDER BY, LIMIT.
-- ----------------------------------------------------------------------------
SELECT
  awb,
  requested_pickup_date,
  actual_pickup_date,
  pickup_delay_days,
  destination_address
FROM SHIPMENTS
WHERE delivery_status_id IS NULL
ORDER BY requested_pickup_date ASC, awb ASC
LIMIT 10;

-- ----------------------------------------------------------------------------
-- Query 3
-- (a) Kebutuhan Informasi: Pelacakan detail lengkap satu nomor resi AWB
--     ('AWB0000001') mencakup shipper, alamat asal, platform, pembayaran,
--     cabang asal-tujuan, status pickup, dan status pengiriman (K-01, K-04).
-- (b) Teknik SQL: INNER JOIN multi-tabel dan LEFT JOIN (untuk status nullable).
-- ----------------------------------------------------------------------------
SELECT
  sh.awb,
  sp.shipper_name,
  sa.shipper_address,
  pl.platform_name,
  pm.payment_method_name,
  bo.branch_code AS origin_branch,
  bd.branch_code AS destination_branch,
  sh.destination_address,
  sh.requested_pickup_date,
  sh.actual_pickup_date,
  sh.pickup_delay_days,
  ps.status_name AS pickup_status,
  COALESCE(ds.status_name, 'Belum Tercatat (NULL)') AS delivery_status,
  sh.inbound_origin_time,
  sh.outbound_origin_time,
  sh.inbound_dest_time,
  sh.outbound_dest_time
FROM SHIPMENTS sh
INNER JOIN SHIPPER_ADDRESSES sa ON sh.address_id = sa.address_id
INNER JOIN SHIPPERS sp          ON sa.shipper_id = sp.shipper_id
INNER JOIN PLATFORMS pl         ON sh.platform_id = pl.platform_id
INNER JOIN PAYMENT_METHODS pm   ON sh.payment_method_id = pm.payment_method_id
INNER JOIN BRANCHES bo          ON sh.origin_branch_id = bo.branch_id
INNER JOIN BRANCHES bd          ON sh.destination_branch_id = bd.branch_id
INNER JOIN PICKUP_STATUSES ps   ON sh.pickup_status_id = ps.pickup_status_id
LEFT JOIN DELIVERY_STATUSES ds  ON sh.delivery_status_id = ds.delivery_status_id
WHERE sh.awb = 'AWB0000001';

-- ----------------------------------------------------------------------------
-- Query 4
-- (a) Kebutuhan Informasi: Daftar 20 pengiriman yang berstatus indikasi
--     kecurangan/pengecualian ('suspected fraud', 'double claim',
--     'fake delivery attempt', 'penerima palsu') untuk eskalasi ke tim
--     investigasi sesuai Aturan Bisnis #5 (K-01, K-03).
-- (b) Teknik SQL: INNER JOIN multi-tabel, WHERE IN, ORDER BY, LIMIT.
-- ----------------------------------------------------------------------------
SELECT
  sh.awb,
  sp.shipper_name,
  pl.platform_name,
  bo.branch_code AS origin_branch,
  bd.branch_code AS destination_branch,
  ds.status_name AS delivery_status,
  sh.requested_pickup_date
FROM SHIPMENTS sh
INNER JOIN SHIPPER_ADDRESSES sa ON sh.address_id = sa.address_id
INNER JOIN SHIPPERS sp          ON sa.shipper_id = sp.shipper_id
INNER JOIN PLATFORMS pl         ON sh.platform_id = pl.platform_id
INNER JOIN BRANCHES bo          ON sh.origin_branch_id = bo.branch_id
INNER JOIN BRANCHES bd          ON sh.destination_branch_id = bd.branch_id
INNER JOIN DELIVERY_STATUSES ds ON sh.delivery_status_id = ds.delivery_status_id
WHERE ds.status_name IN (
  'suspected fraud',
  'double claim',
  'fake delivery attempt',
  'penerima palsu'
)
ORDER BY sh.requested_pickup_date DESC, sh.awb ASC
LIMIT 20;

-- ----------------------------------------------------------------------------
-- Query 5
-- (a) Kebutuhan Informasi: Rekapitulasi total volume dan persentase pangsa
--     pengiriman per platform e-commerce untuk laporan manajemen (K-02).
-- (b) Teknik SQL: INNER JOIN, GROUP BY, fungsi agregat COUNT, window SUM, ORDER BY.
-- ----------------------------------------------------------------------------
SELECT
  pl.platform_name,
  COUNT(*) AS total_pengiriman,
  ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS persentase_volume
FROM SHIPMENTS sh
INNER JOIN PLATFORMS pl ON sh.platform_id = pl.platform_id
GROUP BY pl.platform_id, pl.platform_name
ORDER BY total_pengiriman DESC;

-- ----------------------------------------------------------------------------
-- Query 6
-- (a) Kebutuhan Informasi: Kinerja pickup per cabang asal (jumlah pengiriman,
--     rata-rata dan maksimum pickup_delay_days) khusus cabang dengan volume
--     minimal 50.000 pengiriman dan rata-rata delay >= 1,00 hari (K-02).
-- (b) Teknik SQL: INNER JOIN, GROUP BY, agregat COUNT/AVG/MAX, HAVING, ORDER BY.
-- ----------------------------------------------------------------------------
SELECT
  b.branch_code AS origin_branch,
  COUNT(*) AS total_pengiriman,
  ROUND(AVG(sh.pickup_delay_days), 3) AS rata_rata_delay_hari,
  MAX(sh.pickup_delay_days) AS max_delay_hari
FROM SHIPMENTS sh
INNER JOIN BRANCHES b ON sh.origin_branch_id = b.branch_id
GROUP BY b.branch_id, b.branch_code
HAVING COUNT(*) >= 50000
   AND AVG(sh.pickup_delay_days) >= 1.00
ORDER BY rata_rata_delay_hari DESC, total_pengiriman DESC;

-- ----------------------------------------------------------------------------
-- Query 7
-- (a) Kebutuhan Informasi: Top 5 shipper dengan volume pengiriman terbanyak
--     beserta jumlah alamat asal unik yang terdaftar (K-02).
-- (b) Teknik SQL: INNER JOIN multi-tabel, GROUP BY, COUNT, COUNT(DISTINCT), LIMIT.
-- ----------------------------------------------------------------------------
SELECT
  sp.shipper_name,
  COUNT(*) AS total_pengiriman,
  COUNT(DISTINCT sa.address_id) AS jumlah_alamat_terdaftar
FROM SHIPMENTS sh
INNER JOIN SHIPPER_ADDRESSES sa ON sh.address_id = sa.address_id
INNER JOIN SHIPPERS sp          ON sa.shipper_id = sp.shipper_id
GROUP BY sp.shipper_id, sp.shipper_name
ORDER BY total_pengiriman DESC, sp.shipper_name ASC
LIMIT 5;

-- ----------------------------------------------------------------------------
-- Query 8
-- (a) Kebutuhan Informasi: Laporan tren performa pengiriman per bulan (total
--     pengiriman, jumlah sukses/diterima, dan tingkat keberhasilan) (K-02).
-- (b) Teknik SQL: LEFT JOIN, DATE_FORMAT, GROUP BY, SUM(CASE WHEN), ORDER BY.
-- ----------------------------------------------------------------------------
SELECT
  DATE_FORMAT(sh.requested_pickup_date, '%Y-%m') AS bulan,
  COUNT(*) AS total_pengiriman,
  SUM(CASE
        WHEN ds.status_name IN ('diterima', 'sukses pengiriman') THEN 1
        ELSE 0
      END) AS jumlah_sukses,
  ROUND(
    SUM(CASE
          WHEN ds.status_name IN ('diterima', 'sukses pengiriman') THEN 1
          ELSE 0
        END) * 100.0 / COUNT(*),
    2
  ) AS persen_sukses
FROM SHIPMENTS sh
LEFT JOIN DELIVERY_STATUSES ds ON sh.delivery_status_id = ds.delivery_status_id
GROUP BY DATE_FORMAT(sh.requested_pickup_date, '%Y-%m')
ORDER BY bulan ASC;

-- ----------------------------------------------------------------------------
-- Query 9
-- (a) Kebutuhan Informasi: Top 10 rute antar-cabang (origin -> destination)
--     tersibuk beserta rata-rata durasi transit antar-cabang dalam jam (K-02).
-- (b) Teknik SQL: Dual INNER JOIN ke tabel BRANCHES, TIMESTAMPDIFF, GROUP BY,
--     HAVING, ORDER BY, LIMIT.
-- ----------------------------------------------------------------------------
SELECT
  bo.branch_code AS origin_branch,
  bd.branch_code AS destination_branch,
  COUNT(*) AS total_pengiriman,
  ROUND(
    AVG(TIMESTAMPDIFF(MINUTE, sh.outbound_origin_time, sh.inbound_dest_time)) / 60.0,
    2
  ) AS rata_rata_transit_jam
FROM SHIPMENTS sh
INNER JOIN BRANCHES bo ON sh.origin_branch_id = bo.branch_id
INNER JOIN BRANCHES bd ON sh.destination_branch_id = bd.branch_id
WHERE sh.origin_branch_id <> sh.destination_branch_id
GROUP BY bo.branch_id, bo.branch_code, bd.branch_id, bd.branch_code
HAVING COUNT(*) >= 1000
ORDER BY total_pengiriman DESC
LIMIT 10;

-- ----------------------------------------------------------------------------
-- Query 10
-- (a) Kebutuhan Informasi: Distribusi 10 status pengiriman terbanyak yang
--     dibandingkan antara metode pembayaran COD dan Non-COD (K-02).
-- (b) Teknik SQL: INNER JOIN, LEFT JOIN, COALESCE, GROUP BY, SUM(CASE WHEN).
-- ----------------------------------------------------------------------------
SELECT
  COALESCE(ds.status_name, 'Belum Tercatat (NULL)') AS status_pengiriman,
  COUNT(*) AS total_pengiriman,
  SUM(CASE WHEN pm.payment_method_name = 'COD' THEN 1 ELSE 0 END)     AS total_cod,
  SUM(CASE WHEN pm.payment_method_name = 'Non-COD' THEN 1 ELSE 0 END) AS total_non_cod
FROM SHIPMENTS sh
INNER JOIN PAYMENT_METHODS pm  ON sh.payment_method_id = pm.payment_method_id
LEFT JOIN DELIVERY_STATUSES ds ON sh.delivery_status_id = ds.delivery_status_id
GROUP BY COALESCE(ds.status_name, 'Belum Tercatat (NULL)')
ORDER BY total_pengiriman DESC
LIMIT 10;

-- ----------------------------------------------------------------------------
-- Query 11
-- (a) Kebutuhan Informasi: Identifikasi cabang asal dengan rata-rata
--     keterlambatan pickup melebihi rata-rata keterlambatan nasional (K-02).
-- (b) Teknik SQL: Scalar Subquery di dalam klausa HAVING, INNER JOIN, GROUP BY.
-- ----------------------------------------------------------------------------
SELECT
  b.branch_code AS origin_branch,
  COUNT(*) AS total_pengiriman,
  ROUND(AVG(sh.pickup_delay_days), 4) AS rata_rata_delay_cabang,
  ROUND((SELECT AVG(pickup_delay_days) FROM SHIPMENTS), 4) AS rata_rata_delay_nasional
FROM SHIPMENTS sh
INNER JOIN BRANCHES b ON sh.origin_branch_id = b.branch_id
GROUP BY b.branch_id, b.branch_code
HAVING AVG(sh.pickup_delay_days) > (SELECT AVG(pickup_delay_days) FROM SHIPMENTS)
ORDER BY rata_rata_delay_cabang DESC;

-- ----------------------------------------------------------------------------
-- Query 12
-- (a) Kebutuhan Informasi: Daftar shipper dengan jumlah kasus indikasi
--     kecurangan (suspected fraud / double claim) di atas rata-rata kasus per
--     shipper untuk prioritas audit mitra (K-02, K-03).
-- (b) Teknik SQL: Derived Table Subquery di dalam klausa HAVING, INNER JOIN,
--     GROUP BY, ORDER BY.
-- ----------------------------------------------------------------------------
SELECT
  sp.shipper_name,
  COUNT(*) AS total_kasus_fraud
FROM SHIPMENTS sh
INNER JOIN SHIPPER_ADDRESSES sa ON sh.address_id = sa.address_id
INNER JOIN SHIPPERS sp          ON sa.shipper_id = sp.shipper_id
INNER JOIN DELIVERY_STATUSES ds ON sh.delivery_status_id = ds.delivery_status_id
WHERE ds.status_name IN ('suspected fraud', 'double claim')
GROUP BY sp.shipper_id, sp.shipper_name
HAVING COUNT(*) > (
  SELECT AVG(sub.jumlah_kasus)
  FROM (
    SELECT COUNT(*) AS jumlah_kasus
    FROM SHIPMENTS sh2
    INNER JOIN SHIPPER_ADDRESSES sa2 ON sh2.address_id = sa2.address_id
    INNER JOIN DELIVERY_STATUSES ds2 ON sh2.delivery_status_id = ds2.delivery_status_id
    WHERE ds2.status_name IN ('suspected fraud', 'double claim')
    GROUP BY sa2.shipper_id
  ) AS sub
)
ORDER BY total_kasus_fraud DESC, sp.shipper_name ASC;
