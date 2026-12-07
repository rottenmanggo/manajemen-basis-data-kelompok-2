# Implementasi Basis Data Logistik Pengiriman Barang di Indonesia (BAB III)

Direktori ini berisi skrip SQL dan draf laporan **BAB III (Implementasi Basis Data)** untuk proyek *Case Project Manajemen Basis Data* Kelompok 10 pada DBMS **MySQL 8.0**.

## Daftar Berkas

1. `01_ddl.sql` — Pembuatan database `logistik_db`, tabel staging `stg_shipments`, dan 8 tabel ternormalisasi (3NF) lengkap dengan `PRIMARY KEY`, `FOREIGN KEY`, `UNIQUE`, `NOT NULL`, dan `CHECK`.
2. `02_load_staging.sql` — Aktivasi `local_infile` pada server dan pemuatan 1.000.000 baris dari `/Users/test/Downloads/Cleann/combined_clean.csv` ke `stg_shipments` menggunakan `LOAD DATA LOCAL INFILE`.
3. `03_transform_load.sql` — Pembersihan data (konversi nilai kosong dan `'N/A'` menjadi `NULL`), pengaman deduplikasi `awb`, pengisian 7 tabel master terlebih dahulu lalu `SHIPMENTS`, pembaruan statistik (`ANALYZE TABLE`), dan kueri rekonsiliasi jumlah baris serta integritas referensial.
4. `04_queries.sql` — 12 kueri pemenuhan kebutuhan informasi operasional dan analitik (mencakup `SELECT/WHERE/ORDER BY`, `INNER/LEFT JOIN`, `GROUP BY/HAVING/agregat`, window function, serta `Subquery`).
5. `05_views_procs_triggers.sql` — Implementasi dan pengujian `VIEW`, `STORED PROCEDURE`, tabel `log_audit` + `TRIGGER`, serta blok `TRANSACTION` (`COMMIT` dan `ROLLBACK`) yang mendemonstrasikan properti ACID.
6. `BAB_III_Draf_Laporan.md` — Draf narasi, tabel, dan ringkasan hasil eksekusi BAB III siap salin ke dokumen laporan Word.

---

## Prasyarat & Konfigurasi `local_infile`

- **MySQL Server 8.0** aktif di komputer lokal.
- Berkas sumber `/Users/test/Downloads/Cleann/combined_clean.csv` tersedia.
- Karena `LOAD DATA LOCAL INFILE` digunakan pada `02_load_staging.sql`, klien `mysql` **wajib** dijalankan dengan flag `--local-infile=1` (atau aktifkan opsi `OPT_LOCAL_INFILE=1` pada koneksi MySQL Workbench / DBeaver):
  - Di **MySQL Workbench**: *Edit Connection → Advanced → Others*, tambahkan `OPT_LOCAL_INFILE=1`.
  - Di **DBeaver**: *Edit Connection → Driver Properties*, ubah `allowLoadLocalInfile` menjadi `true`.

---

## Urutan Menjalankan Skrip via CLI

Jalankan seluruh berkas secara berurutan dari direktori kerja ini (ganti `<user>` dengan pengguna MySQL Anda, misalnya `root`; sistem akan meminta kata sandi secara interaktif):

```bash
/usr/local/mysql/bin/mysql -u <user> -p --table < "01_ddl.sql"
/usr/local/mysql/bin/mysql --local-infile=1 -u <user> -p --table < "02_load_staging.sql"
/usr/local/mysql/bin/mysql -u <user> -p --table < "03_transform_load.sql"
/usr/local/mysql/bin/mysql -u <user> -p --table < "04_queries.sql"
/usr/local/mysql/bin/mysql -u <user> -p --table < "05_views_procs_triggers.sql"
```

> Catatan: Apabila `mysql` sudah ada di `PATH` sistem, cukup panggil `mysql` tanpa awalan `/usr/local/mysql/bin/`.

---

## Panduan Pengambilan Tangkapan Layar (Screenshot) untuk Laporan BAB III

Sesuai template laporan Bab III, ambil tangkapan layar dari output terminal atau MySQL Workbench/DBeaver untuk bagian berikut:

1. **Subbab 3.2 (DDL — Gambar 3.1)**
   - Hasil `SHOW TABLES;` dan `DESCRIBE` untuk 8 tabel final (atau diagram EER/ERD hasil *Reverse Engineer* di MySQL Workbench/DBeaver).
2. **Subbab 3.3 (Impor & Rekonsiliasi — Tabel 14)**
   - Output `02_load_staging.sql`: `total_baris_staging = 1000000` dan pratinjau 5 baris pertama.
   - Output `03_transform_load.sql`: tabel perbandingan `COUNT(*)` seluruh tabel (`stg_shipments` vs 8 tabel ternormalisasi), tabel rekonsiliasi nilai `NULL`, dan tabel verifikasi *orphan foreign key* (semuanya `0`).
3. **Subbab 3.4 (Query Pemenuhan Kebutuhan Informasi — Gambar 3.2 dst.)**
   - Jalankan Query 1 s.d. Query 12 dari `04_queries.sql` dan ambil tangkapan layar tabel hasilnya masing-masing.
4. **Subbab 3.5 (View, Stored Procedure, Trigger, dan Transaksi)**
   - Hasil `SELECT * FROM v_ringkasan_pengiriman_platform ... LIMIT 15;`.
   - Hasil `CALL sp_get_shipments_by_branch('JKT', 10);`.
   - Hasil uji skenario `COMMIT`, skenario `ROLLBACK`, dan isi tabel `log_audit` yang menunjukkan pencatatan otomatis oleh `trg_audit_shipments_delivery_status`.
