# BAB III
# IMPLEMENTASI BASIS DATA

> **Catatan penggunaan:** Draf ini siap disalin ke dokumen laporan Word Kelompok 10. Lengkapi bagian tangkapan layar (*screenshot*) pada tempat yang ditandai sesuai hasil eksekusi lokal di MySQL Workbench / DBeaver / Terminal.

---

## 3.1 Lingkungan Implementasi

Implementasi basis data logistik dilakukan pada lingkungan lokal dengan rincian perangkat lunak dan perangkat keras sebagaimana tercantum pada Tabel 3.1.

**Tabel 3.1 Spesifikasi Lingkungan Implementasi**

| Komponen | Spesifikasi |
|---|---|
| DBMS dan versi | MySQL Community Server 8.0.46 (GPL, arsitektur `arm64`) |
| Tools | `mysql` CLI (`8.0.46`) dan MySQL Workbench / DBeaver |
| Sistem operasi dan perangkat keras | macOS 27.0.1 (Build 26A434), Apple M4, RAM 16 GB |

---

## 3.2 Pembuatan Database dan Tabel (DDL)

Tahap implementasi diawali dengan pembuatan basis data `logistik_db` menggunakan *character set* `utf8mb4` dan *collation* `utf8mb4_unicode_ci`, dilanjutkan dengan pembuatan satu tabel *staging* (`stg_shipments`) dan delapan tabel ternormalisasi 3NF (`SHIPPERS`, `SHIPPER_ADDRESSES`, `PLATFORMS`, `BRANCHES`, `PAYMENT_METHODS`, `PICKUP_STATUSES`, `DELIVERY_STATUSES`, serta `SHIPMENTS`) menggunakan *storage engine* `InnoDB`. Seluruh perintah DDL dikemas dalam skrip `01_ddl.sql`.

Ringkasan perintah DDL utama yang dijalankan adalah sebagai berikut:

```sql
DROP DATABASE IF EXISTS logistik_db;
CREATE DATABASE logistik_db
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;
USE logistik_db;

-- Contoh struktur tabel induk, bertingkat, dan transaksi utama
CREATE TABLE SHIPPERS (
  shipper_id   INT AUTO_INCREMENT,
  shipper_name VARCHAR(100) NOT NULL,
  CONSTRAINT pk_shippers PRIMARY KEY (shipper_id),
  CONSTRAINT uk_shippers_name UNIQUE (shipper_name)
) ENGINE=InnoDB;

CREATE TABLE SHIPPER_ADDRESSES (
  address_id      INT AUTO_INCREMENT,
  shipper_id      INT NOT NULL,
  shipper_address VARCHAR(255) NOT NULL,
  CONSTRAINT pk_shipper_addresses PRIMARY KEY (address_id),
  CONSTRAINT uk_shipper_addr_unique UNIQUE (shipper_id, shipper_address),
  CONSTRAINT fk_shipper_addresses_shipper
    FOREIGN KEY (shipper_id) REFERENCES SHIPPERS (shipper_id)
    ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE SHIPMENTS (
  awb                   VARCHAR(20) NOT NULL,
  address_id            INT NOT NULL,
  platform_id           INT NOT NULL,
  payment_method_id     INT NOT NULL,
  origin_branch_id      INT NOT NULL,
  destination_branch_id INT NOT NULL,
  pickup_status_id      INT NOT NULL,
  delivery_status_id    INT NULL,
  destination_address   VARCHAR(255) NOT NULL,
  requested_pickup_date DATE NOT NULL,
  actual_pickup_date    DATE NULL,
  pickup_delay_days     INT NULL,
  inbound_origin_time   DATETIME NULL,
  outbound_origin_time  DATETIME NULL,
  inbound_dest_time     DATETIME NULL,
  outbound_dest_time    DATETIME NULL,
  CONSTRAINT pk_shipments PRIMARY KEY (awb),
  CONSTRAINT chk_pickup_delay_nonneg
    CHECK (pickup_delay_days IS NULL OR pickup_delay_days >= 0),
  CONSTRAINT fk_shipments_address
    FOREIGN KEY (address_id) REFERENCES SHIPPER_ADDRESSES (address_id)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT fk_shipments_platform
    FOREIGN KEY (platform_id) REFERENCES PLATFORMS (platform_id)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT fk_shipments_payment
    FOREIGN KEY (payment_method_id) REFERENCES PAYMENT_METHODS (payment_method_id)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT fk_shipments_origin_branch
    FOREIGN KEY (origin_branch_id) REFERENCES BRANCHES (branch_id)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT fk_shipments_dest_branch
    FOREIGN KEY (destination_branch_id) REFERENCES BRANCHES (branch_id)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT fk_shipments_pickup_status
    FOREIGN KEY (pickup_status_id) REFERENCES PICKUP_STATUSES (pickup_status_id)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT fk_shipments_delivery_status
    FOREIGN KEY (delivery_status_id) REFERENCES DELIVERY_STATUSES (delivery_status_id)
    ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;
```

Seluruh `FOREIGN KEY` menerapkan aturan `ON UPDATE CASCADE ON DELETE RESTRICT` untuk mencegah penghapusan data referensi yang masih digunakan oleh transaksi pengiriman, sedangkan batasan `CHECK (pickup_delay_days IS NULL OR pickup_delay_days >= 0)` menegakkan aturan bisnis bahwa nilai keterlambatan penjemputan tidak boleh negatif.

> **Gambar 3.1** *[Lampirkan tangkapan layar hasil eksekusi `SHOW TABLES;` dan `DESCRIBE SHIPMENTS;` / tabel master lainnya]*

---

## 3.3 Impor Dataset dan Pengisian Data (DML)

Pengisian basis data mengikuti alur *Extract–Transform–Load* (ETL) melalui dua skrip SQL: `02_load_staging.sql` dan `03_transform_load.sql`.

1. **Pemuatan ke Tabel Staging (`02_load_staging.sql`):**
   Dataset sumber yang digunakan pada tahap implementasi ini adalah berkas `combined_clean.csv` sebanyak **1.000.000 baris** (18 kolom dengan penanda `source_row`, berformat akhir baris `CRLF` `\r\n`), yang merupakan hasil deduplikasi `AWB` dari berkas mentah `combined.csv` (1.519.204 baris, dengan 519.204 baris duplikat tersimpan terpisah pada `combined_duplicates_removed.csv`). Fitur `local_infile` diaktifkan pada sisi server (`SET GLOBAL local_infile = 1;`) dan klien (`--local-infile=1`), lalu berkas dimuat menggunakan perintah `LOAD DATA LOCAL INFILE` ke `stg_shipments`. Hasil verifikasi awal menunjukkan `total_baris_staging = 1.000.000` dan `total_awb_unik = 1.000.000`.

2. **Pembersihan Data (`03_transform_load.sql`):**
   - Seluruh kolom teks dibersihkan dari spasi berlebih menggunakan `TRIM()`.
   - Pada kolom `delivery_status`, nilai string kosong (`''`) maupun teks literal `'N/A'` distandardisasi menjadi `NULL` (teridentifikasi sebanyak **91.561 baris**).
   - Pada kolom waktu pelacakan (`inbound_origin_time`, `outbound_origin_time`, `inbound_dest_time`, `outbound_dest_time`) serta `actual_pickup_date` dan `pickup_delay_days`, sel kosong (`''`) diubah menjadi `NULL` tanpa diisi nilai *default* agar tetap merepresentasikan kejadian yang belum terjadi.
   - Disertakan pula langkah pengaman deduplikasi `AWB` pada `stg_shipments` (`DELETE ... INNER JOIN` mempertahankan `MAX(stg_id)` per `awb`) agar skrip tetap aman apabila suatu saat dijalankan ulang dengan sumber mentah yang masih memuat *snapshot* ganda.

3. **Pengisian Tabel Ternormalisasi (`INSERT ... SELECT`):**
   Tabel diisi secara berurutan dimulai dari enam tabel master independen (`SHIPPERS`, `PLATFORMS`, `BRANCHES`, `PAYMENT_METHODS`, `PICKUP_STATUSES`, `DELIVERY_STATUSES`), dilanjutkan dengan tabel master bertingkat (`SHIPPER_ADDRESSES`), dan terakhir tabel transaksi utama (`SHIPMENTS`) dengan menggabungkan (`INNER JOIN` / `LEFT JOIN`) ketujuh tabel referensi untuk memetakan setiap *foreign key* secara tepat. Nilai waktu berpresisi mikrodetik pada berkas CSV dikonversi secara aman ke tipe `DATETIME` menggunakan `CAST(LEFT(..., 19) AS DATETIME)`.

4. **Rekonsiliasi Data:**
   Setelah seluruh tabel terisi dan statistik tabel diperbarui melalui `ANALYZE TABLE`, dilakukan pemeriksaan jumlah baris, konsistensi nilai `NULL`, serta pemeriksaan *orphan row* pada seluruh *foreign key*. Hasil rekonsiliasi dirangkum pada Tabel 3.2.

**Tabel 3.2 Rekonsiliasi Hasil Impor dan Normalisasi**

| Tabel | Jumlah Baris | Keterangan |
|---|---:|---|
| `stg_shipments` (staging) | 1.000.000 | Sama persis dengan jumlah baris data pada `combined_clean.csv` (`AWB unik = 1.000.000`) |
| `SHIPPERS` | 30 | Data unik pengirim (*shipper*) |
| `SHIPPER_ADDRESSES` | 4.500 | Kombinasi unik `(shipper_id, shipper_address)` |
| `PLATFORMS` | 10 | Platform *e-commerce* unik |
| `BRANCHES` | 15 | Gabungan unik kode cabang asal (`origin_branch`) dan tujuan (`destination_branch`) |
| `PAYMENT_METHODS` | 2 | Metode pembayaran (`COD` dan `Non-COD`) |
| `PICKUP_STATUSES` | 5 | Kategori status penjemputan |
| `DELIVERY_STATUSES` | 27 | Kategori status pengiriman (`N/A` dikecualikan dan dipetakan menjadi `NULL`) |
| `SHIPMENTS` | 1.000.000 | Cocok 100% dengan jumlah baris unik pada `stg_shipments` |

**Verifikasi Tambahan Hasil Rekonsiliasi:**
- Konsistensi `NULL` status pengiriman: `stg_shipments` dengan `delivery_status IS NULL` berjumlah **91.561** baris, tepat sama dengan `SHIPMENTS` dengan `delivery_status_id IS NULL` (**91.561** baris).
- Konsistensi `NULL` waktu pelacakan pada `SHIPMENTS`: `inbound_origin_time` (**90.124**), `outbound_origin_time` (**90.124**), `inbound_dest_time` (**170.124**), dan `outbound_dest_time` (**290.124**).
- Integritas referensial (*orphan FK check*): seluruh delapan pemeriksaan relasi (`SHIPPER_ADDRESSES → SHIPPERS` dan 7 FK pada `SHIPMENTS`) menghasilkan nilai **0**, membuktikan tidak ada *orphan row*.

---

## 3.4 Query Pemenuhan Kebutuhan Informasi

Untuk menjawab kebutuhan informasi operasional dan analitik (kode `K-01` s.d. `K-04` pada Bab 2.4 serta Aturan Bisnis pada Bab 2.3), disusun **12 kueri SQL** pada berkas `04_queries.sql` yang seluruhnya telah dieksekusi dan diverifikasi pada 1.000.000 baris `SHIPMENTS`. Daftar kueri beserta teknik SQL dan ringkasan hasilnya disajikan pada Tabel 3.3.

**Tabel 3.3 Daftar Query Pemenuhan Kebutuhan Informasi**

| No | Kebutuhan Informasi (Kode) | Teknik SQL | Ringkasan Hasil Eksekusi |
|---:|---|---|---|
| 1 | 10 pengiriman terbaru dengan keterlambatan *pickup* tertinggi (`>= 3` hari) untuk evaluasi SLA penjemputan (`K-01`) | `SELECT, WHERE, ORDER BY, LIMIT` | Menampilkan 10 resi tertunda maksimal `5` hari pada `2025-12-30` (mis. `AWB0010251`, `AWB0010506`) |
| 2 | 10 pengiriman tertua yang belum memiliki status pengiriman (`delivery_status_id IS NULL`) (`K-01`) | `SELECT, WHERE (IS NULL), ORDER BY, LIMIT` | Menampilkan 10 resi paling awal (`2025-01-01`, mis. `AWB0000896`, `AWB0003197`) |
| 3 | Pelacakan detail lengkap satu nomor resi (`AWB0000001`) lintas 8 tabel (`K-01, K-04`) | `INNER JOIN` multi-tabel + `LEFT JOIN` | `AWB0000001` (`SellerJ`, `Tokopedia`, `Non-COD`, `JOG → JOG`, `picked`, `diterima`) |
| 4 | Daftar 20 pengiriman berindikasi *fraud*/pengecualian untuk eskalasi tim investigasi (`K-01, K-03`) | `INNER JOIN` multi-tabel, `WHERE IN`, `ORDER BY, LIMIT` | Menampilkan 20 resi terbaru dengan status `fake delivery attempt`, `double claim`, `suspected fraud`, dan `penerima palsu` |
| 5 | Rekapitulasi volume dan persentase pangsa pengiriman per *platform* (`K-02`) | `INNER JOIN`, `GROUP BY`, `COUNT(*)`, *window function* `SUM(...) OVER ()` | 10 *platform* terdistribusi merata (±9,96%–10,04% per *platform*, tertinggi `Lazada` 100.351 resi) |
| 6 | Kinerja keterlambatan *pickup* per cabang asal dengan volume `>= 50.000` dan rata-rata `>= 1,00` hari (`K-02`) | `INNER JOIN`, `GROUP BY`, `COUNT/AVG/MAX`, `HAVING`, `ORDER BY` | Seluruh 15 cabang memenuhi ambang (`BTH` tertinggi 1,173 hari; `JOG` terendah 1,158 hari) |
| 7 | Top 5 *shipper* dengan volume pengiriman terbanyak beserta jumlah alamat aktif (`K-02`) | `INNER JOIN` multi-tabel, `GROUP BY`, `COUNT`, `COUNT(DISTINCT)`, `LIMIT` | Peringkat teratas: `SellerC` (33.731), `ShipperB` (33.700), `TokoA` (33.534), `ShipperG` (33.521), `ShipperH` (33.508), masing-masing 150 alamat |
| 8 | Laporan tren volume dan tingkat keberhasilan pengiriman bulanan (`K-02`) | `LEFT JOIN`, `DATE_FORMAT`, `GROUP BY`, `SUM(CASE WHEN)` | 12 bulan (`2025-01` s.d. `2025-12`), rasio sukses (`diterima` + `sukses pengiriman`) stabil di kisaran 39,81%–40,17% |
| 9 | Top 10 rute antar-cabang tersibuk beserta rata-rata durasi transit dalam jam (`K-02`) | Dual `INNER JOIN` ke `BRANCHES`, `TIMESTAMPDIFF`, `GROUP BY`, `HAVING`, `LIMIT` | Rute terpadat `PNK → SOQ` (4.646 resi, rata-rata 53,52 jam) dan `SMG → SBY` (4.638 resi, 52,77 jam) |
| 10 | Perbandingan 10 status pengiriman terbanyak berdasarkan metode bayar `COD` vs `Non-COD` (`K-02`) | `INNER JOIN`, `LEFT JOIN`, `COALESCE`, `GROUP BY`, `SUM(CASE WHEN)` | Teratas: `diterima` (200.069: 100.101 COD / 99.968 Non-COD), `dalam pengiriman` (200.047), `sukses pengiriman` (199.884), dan `Belum Tercatat (NULL)` (91.561) |
| 11 | Cabang asal dengan rata-rata keterlambatan *pickup* di atas rata-rata nasional (`K-02`) | *Scalar Subquery* pada `HAVING`, `INNER JOIN`, `GROUP BY` | 8 cabang (`BTH`, `SMG`, `JKT`, `MDN`, `SBY`, `DPS`, `PLM`, `MKS`) melampaui rata-rata nasional `1,1649` hari |
| 12 | Daftar *shipper* dengan jumlah kasus `suspected fraud` / `double claim` di atas rata-rata per *shipper* (`K-02, K-03`) | *Derived Table Subquery* pada `HAVING`, `INNER JOIN`, `GROUP BY` | 15 *shipper* teratas di atas rata-rata, dipimpin `SellerD` (874 kasus), `SellerB` (871), dan `ShipperE` (858) |

Contoh kode SQL untuk beberapa kueri perwakilan (Query 3, Query 6, dan Query 11) adalah sebagai berikut (seluruh 12 kueri lengkap tercantum pada berkas `04_queries.sql`):

```sql
-- Query 3: Pelacakan detail lengkap 1 AWB lintas 8 tabel
SELECT
  sh.awb, sp.shipper_name, sa.shipper_address, pl.platform_name,
  pm.payment_method_name, bo.branch_code AS origin_branch,
  bd.branch_code AS destination_branch, sh.destination_address,
  sh.requested_pickup_date, sh.actual_pickup_date, sh.pickup_delay_days,
  ps.status_name AS pickup_status,
  COALESCE(ds.status_name, 'Belum Tercatat (NULL)') AS delivery_status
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

-- Query 6: Kinerja pickup per cabang asal (GROUP BY + HAVING + Agregat)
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

-- Query 11: Cabang dengan rata-rata delay melebihi rata-rata nasional (Subquery)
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
```

> **Gambar 3.2** *[Lampirkan tangkapan layar hasil eksekusi Query 1 s.d. Query 12]*

---

## 3.5 View, Stored Procedure, Trigger, dan Transaksi

Untuk mendukung kebutuhan penyajian laporan agregat, modularisasi akses data cabang, jejak audit perubahan status, serta keandalan transaksi, diimplementasikan objek basis data lanjutan pada skrip `05_views_procs_triggers.sql`:

### 1. View (`v_ringkasan_pengiriman_platform`)
*View* ini menyajikan ringkasan agregat jumlah pengiriman dan rata-rata keterlambatan berdasarkan *platform*, metode pembayaran, dan status pengiriman. Objek ini disiapkan khusus untuk peran **Manajer Operasional** agar dapat memantau kinerja tanpa mengakses data rinci alamat pengirim maupun penerima (*principle of least privilege*).

```sql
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
```

Hasil pengujian menampilkan ringkasan agregat dengan baris teratas `Mengantar | Non-COD | sukses pengiriman | 10330 | 1.00`.

### 2. Stored Procedure (`sp_get_shipments_by_branch`)
*Stored procedure* ini menerima parameter kode cabang asal (`p_branch_code`) dan batas jumlah baris (`p_limit`) untuk mengembalikan daftar pengiriman terbaru dari cabang tersebut secara terstandar.

```sql
DELIMITER //
CREATE PROCEDURE sp_get_shipments_by_branch(
  IN p_branch_code VARCHAR(5),
  IN p_limit INT
)
BEGIN
  SELECT
    sh.awb, sp.shipper_name, pl.platform_name,
    bo.branch_code AS origin_branch, bd.branch_code AS destination_branch,
    ps.status_name AS pickup_status,
    COALESCE(ds.status_name, 'Belum Tercatat (NULL)') AS delivery_status,
    sh.requested_pickup_date, sh.pickup_delay_days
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
```

Pemanggilan `CALL sp_get_shipments_by_branch('JKT', 10);` mengembalikan 10 resi terbaru dari cabang `JKT` (mis. `AWB0010995`, `AWB0033710`, `AWB0038624`).

### 3. Tabel Audit dan Trigger (`log_audit` & `trg_audit_shipments_delivery_status`)
*Trigger* `AFTER UPDATE` pada tabel `SHIPMENTS` bertugas mencatat secara otomatis setiap perubahan kolom `delivery_status_id` ke dalam tabel `log_audit`. Perbandingan menggunakan operator *null-safe* `<=>` agar perubahan dari `NULL` ke suatu status tetap terekam.

```sql
CREATE TABLE IF NOT EXISTS log_audit (
  audit_id   BIGINT AUTO_INCREMENT PRIMARY KEY,
  tabel      VARCHAR(50) NOT NULL,
  aksi       VARCHAR(20) NOT NULL,
  awb        VARCHAR(20) NOT NULL,
  pengguna   VARCHAR(100) NOT NULL,
  waktu      TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  keterangan TEXT NOT NULL
) ENGINE=InnoDB;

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
```

### 4. Transaksi dan Penerapan Sifat ACID
Pengujian transaksi menggunakan dua skenario pada resi uji `AWB9999999`:
- **Skenario A (`COMMIT`):** Menyisipkan `AWB9999999` (`delivery_status_id = NULL`), lalu memperbarui statusnya menjadi `'diterima'` dalam satu blok `START TRANSACTION ... COMMIT;`. Hasil verifikasi menunjukkan status berubah menjadi `diterima` dan tabel `log_audit` mencatat `delivery_status_id berubah dari NULL menjadi 9` atas pengguna `root@localhost`.
- **Skenario B (`ROLLBACK`):** Memperbarui `AWB9999999` ke status `'barang hilang'` lalu membatalkannya dengan `ROLLBACK;`. Hasil verifikasi menunjukkan status `AWB9999999` tetap `diterima` dan tidak ada baris audit baru dari transaksi yang dibatalkan tersebut. Setelah pengujian, baris uji `AWB9999999` dibersihkan dari `SHIPMENTS` sehingga jumlah data akhir tetap tepat **1.000.000 baris**.

Penerapan keempat sifat **ACID** pada blok transaksi di atas adalah sebagai berikut:
1. **Atomicity (Atomisitas):** Operasi `INSERT`/`UPDATE` pada `SHIPMENTS` dan penyisipan baris audit oleh *trigger* `trg_audit_shipments_delivery_status` pada `log_audit` dieksekusi sebagai satu kesatuan utuh. Jika transaksi di-`COMMIT`, kedua perubahan disimpan bersama; jika di-`ROLLBACK` (Skenario B), perubahan pada `SHIPMENTS` maupun entri `log_audit` yang sempat dipicu *trigger* ikut dibatalkan seluruhnya.
2. **Consistency (Konsistensi):** Setiap operasi di dalam transaksi wajib memenuhi seluruh *constraint* basis data (`PRIMARY KEY`, `FOREIGN KEY`, `NOT NULL`, dan `CHECK (pickup_delay_days IS NULL OR pickup_delay_days >= 0)`), sehingga basis data selalu berpindah dari satu keadaan valid ke keadaan valid berikutnya.
3. **Isolation (Isolasi):** Pada mesin penyimpanan `InnoDB` (tingkat isolasi *default* `REPEATABLE READ`), perubahan status yang belum di-`COMMIT` tidak terlihat oleh transaksi lain yang berjalan bersamaan, mencegah pembacaan data sementara (*dirty read*).
4. **Durability (Ketahanan):** Begitu `COMMIT` pada Skenario A berhasil, perubahan status `AWB9999999` beserta rekaman `log_audit` ditulis permanen ke penyimpanan (*redo log* dan *tablespace*) sehingga tetap aman meskipun sistem mengalami mati daya atau *restart* setelahnya.

> **Gambar 3.3** *[Lampirkan tangkapan layar hasil uji View, Stored Procedure, Skenario COMMIT & ROLLBACK, dan isi tabel `log_audit`]*
