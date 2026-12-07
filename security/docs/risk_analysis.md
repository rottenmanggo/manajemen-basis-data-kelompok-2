# Analisis Risiko Keamanan Basis Data LogiTrack

PIC: Arif Dwi Febrianto | Bab IV 4.1 | Versi 1.0 — final pengumpulan akademik

## Ruang lingkup dan kondisi awal

Lingkungan pengujian: MySQL 8.4.9 (awal) dan MySQL 8.0.46 port 3307 (validasi integrasi) pada Windows, database `logistik_db`, 1.000 pengiriman sampel. Sumber bukti: `../evidence/00_baseline/02_03_baseline_before_rbac.txt`, screenshot baseline dan pengujian manajer di `../evidence/01_rbac/`. Analisis ini tidak menyatakan bahwa seluruh ancaman telah terjadi. Tingkat risiko merupakan estimasi kualitatif awal, bukan hasil pengukuran insiden.

## Aset dan kebutuhan perlindungan

| Aset | Kerahasiaan | Integritas | Ketersediaan | Alasan |
|---|---|---|---|---|
| shipments | Tinggi | Tinggi | Tinggi | AWB, alamat tujuan, status dan waktu pengiriman |
| shipper_addresses dan shippers | Tinggi | Tinggi | Sedang | Identitas serta alamat pengirim |
| branches, platforms, payment_methods | Sedang | Tinggi | Sedang | Referensi transaksi dan routing |
| pickup_statuses, delivery_statuses | Sedang | Tinggi | Tinggi | Klasifikasi status, termasuk indikasi fraud |
| stg_shipments, dataset CSV, file backup | Tinggi | Tinggi | Tinggi | Salinan data dan pemulihan |
| Akun, role, kredensial | Tinggi | Tinggi | Tinggi | Akses pengguna dan administrasi |
| log_audit | Tinggi | Tinggi | Sedang | Bukti perubahan data dan identitas pelaku |

## Daftar risiko dan mitigasi

Skala kualitatif: kemungkinan (K) dan dampak (D) diberi nilai 1 rendah, 2 sedang, 3 tinggi. Skor K × D: 1–2 rendah, 3–4 sedang, 6–9 tinggi. Penilaian merupakan asumsi rancangan sebelum mitigasi lengkap, untuk ditinjau bersama tim.

| ID | Risiko | K | D | Skor | Mitigasi yang direncanakan | Status berdasarkan bukti |
|---|---|---:|---:|---:|---|---|---|
| R-01 | Pengguna memperoleh data di luar kewenangan | 3 | 3 | 9 | RBAC, least privilege, view dan prosedur terbatas | Manajer/admin tahap awal diuji di 8.4.9; Baca staf JKT/PLM dan regresi diuji di 8.0.46; baca shipper A/B diuji di 8.0.46; kurir A/B tahap baca diuji di 8.0.46 |
| R-02 | SQL injection mengubah maksud query | 2 | 3 | 6 | Parameterized query, validasi input, demo terisolasi | 6/6 PASS demo SQLite oleh tim; integrasi MySQL belum diuji |
| R-03 | Kredensial aplikasi bocor atau disimpan plaintext | 2 | 3 | 6 | Hash adaptif dengan salt (PBKDF2-SHA256 pada demo tim; Argon2id alternatif), rahasia di luar Git | Autentikasi MySQL manajer diuji; PBKDF2 6/6 standalone dan dua hash MySQL terlihat; login terintegrasi belum |
| R-04 | Alamat terbaca melalui data tersimpan, staging atau backup | 3 | 3 | 9 | Enkripsi kolom, pembatasan akses, perlindungan salinan | Akses alamat manajer, admin, staf JKT, shipper A dan kurir A ditolak; AES-256-CBC dua sampel pada server tim; enkripsi penuh dan manajemen kunci belum terbukti |
| R-05 | Penyadapan komunikasi atau identitas server palsu | 2 | 3 | 6 | TLS wajib, verifikasi sertifikat dan identitas server | TLS manajer/admin (8.4.9) serta staf JKT/PLM dan shipper A/B dan kurir A/B (8.0.46) diuji; TLS manajer TCP pada macOS juga diuji; verifikasi identitas server belum |
| R-06 | Status pengiriman atau klasifikasi fraud dimanipulasi | 3 | 3 | 9 | Prosedur berotorisasi, kontrol transisi, lindungi tabel status | UPDATE langsung manajer, admin, staf JKT, shipper A dan kurir A ditolak; aturan transisi belum diterapkan |
| R-07 | Identitas pelaku perubahan salah atau audit dimanipulasi | 2 | 3 | 6 | Perbaiki atribusi sesi trigger, lindungi audit | Trigger lokal awal tersedia; DELETE audit admin ditolak; tim mencatat USER() dan CURRENT_USER() pada tiga trigger, INSERT/status UPDATE/DELETE terlihat; atribusi non-root dan rollback belum diuji |
| R-08 | Data hilang akibat kesalahan operasi | 2 | 3 | 6 | Pembatasan DELETE/DDL, backup dan uji restore | File backup awal tercatat; DELETE admin ditolak; restore belum dibuktikan |
| R-09 | Akses lintas cabang, shipper atau penugasan kurir | 3 | 3 | 9 | Pemetaan identitas dan otorisasi tingkat baris | CALL lintas cabang kosong pada JKT dan PLM; NULL tetap 68/64; shipper A/B: CALL NULL 33/39 AWB unik, lintas pemilik kosong; kurir A/B tahap baca diuji di 8.0.46 |
| R-10 | Data atau kredensial ikut terunggah ke Git | 2 | 3 | 6 | .gitignore, review staged files, redaksi bukti, rotasi kredensial bocor | Screenshot git status tersedia; review setiap commit diperlukan |

## Prioritas dan batasan

Prioritaskan otorisasi tingkat objek dan baris, perlindungan alamat, prepared statement, TLS, hashing aplikasi, dan audit. Admin operasional dipisahkan dari DBA/root. Status fraud tidak diberikan sebagai hak UPDATE langsung dan klasifikasi status tidak boleh dapat diubah untuk mengakali aturan tersebut. Detail operasi admin, cakupan cabang, shipper dan kurir masih memerlukan persetujuan tim sebagaimana `access_matrix.md`. Bukti aktual dicatat per pengujian; tidak ada klaim PASS untuk kontrol yang belum diuji.

## Referensi teknis

- MySQL 8.4 Reference Manual, Using Roles: https://dev.mysql.com/doc/refman/8.4/en/roles.html
- MySQL 8.4 Reference Manual, GRANT Statement: https://dev.mysql.com/doc/refman/8.4/en/grant.html
- MySQL 8.4 Reference Manual, CREATE USER Statement: https://dev.mysql.com/doc/refman/8.4/en/create-user.html

## Pembaruan status

Bukti terbaru: 13 skenario admin tahap awal sesuai target, termasuk penolakan akses kolom alamat (1143), penolakan DELETE dan UPDATE tertentu (1142), serta login TLS dan penolakan login tanpa TLS. Skor risiko awal tetap merupakan estimasi kualitatif; belum dihitung ulang sebagai risiko residual.

## Pembaruan validasi MySQL 8.0.46

Restricted view staf gagal dengan Error 1143 pada dua versi Windows; akar penyebab belum terkonfirmasi. Jalur pengganti stored procedure memberi hasil sesuai target untuk tiga skenario JKT; SELECT view dicabut dari role. Bukti tersedia pada `../evidence/05_mysql80_staff_rbac/16_mysql80_staff_view_error.png` sampai bukti `21_mysql80_staff_final_grants.png`. Regresi setelah REVOKE, uji PLM, verifikasi seluruh AWB pada log final dan TLS staf telah sesuai target. Risiko akses lintas cabang pada cakupan baca demo dimitigasi; operasi tulis staf belum diterapkan; kurir A/B tahap baca kemudian diuji di 8.0.46. Pada tahap historis tersebut belum ada bukti kontrol tambahan; lihat pembaruan tim di bawah.

Pembaruan shipper: kedua log menunjukkan pembatasan akses baca berdasarkan kepemilikan (33 SellerA dan 39 SellerB, tanpa AWB bersama), akses AWB lintas pemilik kosong, dan TLS aktif. Role hanya EXECUTE procedure sendiri. Login B tanpa TLS ditolak dengan Error 1045 (asumsi password benar). Screenshot konfigurasi akun 04 telah diverifikasi: definer terkunci dan kedua akun ssl_type=ANY. Risiko akses lintas shipper pada skenario baca demo telah dimitigasi, bukan seluruh risiko produksi. Operasi tulis dan verifikasi sertifikat belum diterapkan/diuji.

Implementasi kurir: `courier_assignments` dengan satu penugasan aktif per AWB dan dua akun demo, procedure dengan pemeriksaan identitas sesi. Data penugasan sintetis. Tidak ada hak tulis atau akses alamat. Hasil CUR-01 sampai CUR-17 sesuai target; masing-masing lima AWB cocok dengan pemetaan tanpa irisan, akses silang dan AWB tanpa penugasan kosong. Akses langsung dan perubahan yang diuji ditolak. TLS 1.3 aktif, login B tanpa TLS ditolak (asumsi password benar). Risiko lintas penugasan pada cakupan baca demo dimitigasi. Skor risiko awal tidak dihitung ulang. Referensi: https://dev.mysql.com/doc/refman/8.0/en/stored-objects-security.html dan https://dev.mysql.com/doc/refman/8.0/en/account-locking.html.

Alternatif lokal: demo Argon2id dan MySQL prepared statements pada schema terisolasi belum dijalankan berdasarkan arsip ini. Skor risiko awal tidak diubah.


## Pembaruan bukti tim — 8 Desember 2026

R-02: demo SQLite mendukung parameterisasi dan validasi AWB; satu skenario sengaja menunjukkan query rentan. R-03: 6/6 PASS PBKDF2 standalone, dua hash MySQL dengan 600.000 iterasi dan salt berbeda terlihat; source dan login terintegrasi belum diverifikasi. Password demo terlihat pada sumber screenshot: salinan distribusi telah disamarkan, akun uji perlu dirotasi atau dinonaktifkan bila masih digunakan. R-04: AES-256-CBC dua sampel, kecocokan dekripsi 2/2 dan IV berbeda; warning belum dijelaskan, plaintext/backup tidak terbukti terlindungi, CBC bukan enkripsi terautentikasi. R-05: TLS manajer TCP PASS, VERIFY_CA dilewati; kebijakan global secure transport OFF. R-07: log INSERT, UPDATE delivery status dan DELETE terlihat; UPDATE/DELETE audit manajer ditolak. Atribusi aktor non-root, rollback, dan proteksi terhadap DBA belum dibuktikan. Semua bukti berasal dari lingkungan anggota kelompok; tidak dianggap perubahan pada Windows port 3307. R-08 dan R-10 tetap perlu koordinasi restore dan review rahasia sebelum commit. Skor risiko awal tetap; tidak dihitung ulang tanpa evaluasi residual. Rincian: [team_evidence_review.md](team_evidence_review.md).

## Penutupan pengumpulan

Seluruh kelompok kontrol memiliki bukti pada cakupan pengujian atau demonstrasi. Risiko residual tetap ada; status final pengumpulan bukan sertifikasi keamanan produksi. Tidak dilakukan penghitungan ulang skor risiko maupun klaim bahwa pengujian tambahan telah dijalankan.
