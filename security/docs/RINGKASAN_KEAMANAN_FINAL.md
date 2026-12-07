# Ringkasan final keamanan basis data LogiTrack

**Tanggal:** 8 Desember 2026  
**PIC:** Arif Dwi Febrianto  
**Status:** final dokumentasi pengumpulan akademik, berdasarkan bukti yang tersedia.

## 1. Implementasi dan lingkungan

Keamanan LogiTrack menggunakan prinsip least privilege dan pemisahan akun DBA/root dari admin operasional. Pengujian RBAC awal dilakukan pada MySQL 8.4.9 Windows, kemudian implementasi staf, shipper dan kurir divalidasi pada MySQL 8.0.46 port 3307 menggunakan sampel 1.000 pengiriman dengan 1.000 AWB unik dan hasil pemeriksaan orphan foreign key nol. Bukti kontrol tambahan berasal dari anggota kelompok (macOS) dan demonstrasi standalone/SQLite; bukan eksekusi ulang pada Windows port 3307.

## 2. Ringkasan hasil pengujian (untuk Bab IV dan Bab V)

| Kontrol | Hasil aktual | Lingkungan / bukti |
|---|---|---|
| RBAC Manajer | 10 skenario sesuai target pada cakupan awal; SELECT laporan diizinkan, akses langsung dan perubahan yang diuji ditolak | MySQL 8.4.9; [akses laporan](../evidence/01_rbac/04_manager_view_allowed.png) |
| RBAC Admin | 13 skenario sesuai target pada cakupan awal; izin terbatas pada tabel/kolom, perubahan master platform dengan rollback, akses sensitif ditolak | MySQL 8.4.9; bukti `02_admin_rbac/` |
| RBAC Staf | CALL NULL JKT: 68 AWB unik; PLM: 64 AWB unik; akses lintas cabang kosong, akses langsung ditolak | MySQL 8.0.46; [log JKT](../evidence/05_mysql80_staff_rbac/staff_jkt_final_test.txt), [log PLM](../evidence/05_mysql80_staff_rbac/staff_plm_final_test.txt) |
| RBAC Shipper | 16 skenario sesuai target; SellerA 33 AWB, SellerB 39 AWB; akses silang ditolak (hasil kosong) | MySQL 8.0.46; [log A](../evidence/06_mysql80_shipper_rbac/shipper_a_test.txt), [log B](../evidence/06_mysql80_shipper_rbac/shipper_b_test.txt) |
| RBAC Kurir | 17 skenario sesuai target; 5 AWB sintetis per akun, tidak beririsan; AWB lintas penugasan kosong | MySQL 8.0.46; [log A](../evidence/07_mysql80_courier_rbac/courier_a_test.txt), [log B](../evidence/07_mysql80_courier_rbac/courier_b_test.txt) |
| Password hashing | PBKDF2-SHA256 600.000 iterasi; 6/6 skenario standalone, dua hash tersimpan pada MySQL | [Uji hashing](../evidence/08_team_password_hashing/01_pbkdf2_standalone_6_tests.jpeg), [hash tersimpan](../evidence/08_team_password_hashing/03_mysql_stored_hashes_redacted.jpeg) |
| SQL injection | 6/6 skenario demonstrasi sesuai target, termasuk query rentan sebagai pembanding | [Demo SQLite](../evidence/09_team_sqli/01_sqlite_sqli_6_tests.jpeg) |
| Encryption at rest | AES-256-CBC, 2/2 sampel dekripsi cocok; IV berbeda menghasilkan ciphertext berbeda | [Demo AES](../evidence/10_team_encryption_at_rest/02_aes_cbc_results_redacted.jpeg) |
| Encryption in transit | TLS 1.3; akun operasional yang diuji dengan TLS dapat login, pengujian tanpa TLS ditolak | [TLS manajer tim](../evidence/11_team_tls/01_tls_manager_tcp.jpeg); bukti RBAC Windows |
| Audit dan logging | INSERT, perubahan delivery_status_id dan DELETE tercatat; UPDATE/DELETE audit oleh manajer ditolak | [Log audit](../evidence/12_team_audit/02_audit_insert_delete_and_log.jpeg), [penolakan manipulasi](../evidence/12_team_audit/03_audit_manager_tamper_denied.jpeg) |

Catatan: penolakan login tanpa TLS dinilai dengan asumsi password sama dan benar pada pengujian pembanding. Keterangan rinci per skenario dan bukti tersedia dalam [BAB IV 4.1](BAB_IV_4.1.md).

## 3. Kendala dan penyelesaian

Restricted view staf mengalami Error 1143 pada MySQL 8.4.9 dan 8.0.46 Windows walaupun privilege kolom definer tercatat. Akar masalah internal belum terkonfirmasi. Implementasi dialihkan ke stored procedure `sp_staff_get_shipments` dengan `SQL SECURITY DEFINER`, definer terkunci dan filter identitas sesi. SELECT terhadap view lama dicabut dari role staf setelah pengujian. Pola stored procedure juga diterapkan pada shipper dan kurir.

## 4. Perubahan untuk integrasi kelompok

Dataset dan struktur kolom tabel bisnis utama tidak diubah oleh implementasi RBAC. Tiga tabel pendukung yang ditambahkan ialah `user_branch_access` (FK branch_id), `user_shipper_access` (FK shipper_id), dan `courier_assignments` (PK/FK awb). Tambahkan ke ERD pendukung dan kamus data. Penugasan kurir merupakan data demonstrasi, bukan data asli dataset. Akun, role, grant, routine dan dependensi FK baru perlu diperhatikan saat instalasi/backup/restore. `app_users` dan trigger tambahan pada bukti anggota tim tidak otomatis terpasang pada server Arif.

## 5. Kesimpulan dan batasan

Kelima kelompok kontrol keamanan memiliki bukti dalam cakupan akademik yang didemonstrasikan. Implementasi RBAC membatasi hak berdasarkan peran dan, untuk tiga aktor, cakupan baris. Pengujian hashing, parameterisasi, AES, TLS dan audit mendukung rancangan perlindungan kredensial, kerahasiaan dan integritas. Hasil ini tidak menyatakan sistem produksi sepenuhnya aman.

Batasan yang tetap dicatat: operasi tulis staf/shipper/kurir belum lengkap; regresi fungsional manajer/admin pada MySQL 8.0.46 belum lengkap; autentikasi PBKDF2 belum terbukti terintegrasi dengan login aplikasi; SQLI diuji di SQLite; AES hanya demonstrasi dua sampel, bukan enkripsi seluruh tablespace/backup; verifikasi CA/identitas server belum diuji; atribusi audit non-root dan rollback belum terbukti. Source pengujian tambahan tim belum tersedia. Alternatif Argon2id/MySQL lokal belum dieksekusi. Tidak ada pengujian tambahan yang diklaim lulus pada finalisasi arsip ini.

## 6. Dokumen pendukung

- [BAB IV Subbab 4.1 — lengkap dengan bukti](BAB_IV_4.1.md)
- [Matriks hak akses](access_matrix.md)
- [Analisis risiko](risk_analysis.md)
- [Pemeriksaan dan asal bukti tim](team_evidence_review.md)
