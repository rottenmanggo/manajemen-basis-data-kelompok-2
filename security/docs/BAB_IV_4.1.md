# 4.1 Keamanan Basis Data — LogiTrack

**Versi final pengumpulan akademik | 8 Desember 2026**

PIC: Arif Dwi Febrianto. Ruang lingkup: kontrol autentikasi, otorisasi, pencegahan SQL injection, enkripsi data dan komunikasi, serta audit. Hasil RBAC berasal dari lingkungan Windows (MySQL 8.4.9 dan 8.0.46); bukti kontrol tambahan berasal dari anggota kelompok pada macOS dan demonstrasi standalone/SQLite sebagaimana dijelaskan pada masing-masing bagian. Pengujian RBAC memakai 1.000 data sampel, bukan pengujian kapasitas satu juta baris. Ringkasan siap diserahkan: [Ringkasan keamanan](RINGKASAN_KEAMANAN_FINAL.md).

### Implementasi Role-Based Access Control dan Least Privilege

Pengendalian hak akses pada basis data LogiTrack diterapkan menggunakan mekanisme Role-Based Access Control (RBAC) yang tersedia pada MySQL 8.4.9. Implementasi awal dilakukan terhadap aktor Manajer Operasional dengan membuat role `lt_role_manager` dan akun pengguna `lt_manager_demo`.

Role tersebut diberikan hak akses SELECT secara terbatas terhadap view `v_ringkasan_pengiriman_platform`. View menyediakan informasi agregat mengenai platform, metode pembayaran, status pengiriman, jumlah pengiriman, serta rata-rata keterlambatan penjemputan tanpa memberikan akses langsung terhadap data transaksi dan alamat pengirim.

Berdasarkan hasil pengujian menggunakan dataset sampel sebanyak 1.000 baris pengiriman, akun manajer berhasil melakukan autentikasi dan mengaktifkan role yang telah ditetapkan. Pengujian SELECT terhadap view laporan berhasil menampilkan lima baris informasi agregat.

Sebaliknya, percobaan akses langsung terhadap tabel `shipments`, `shipper_addresses`, dan `log_audit`, serta percobaan UPDATE terhadap tabel `shipments`, ditolak oleh MySQL dengan kode kesalahan 1142. Hasil tersebut menunjukkan bahwa prinsip least privilege berhasil diterapkan pada akun Manajer Operasional sesuai dengan skenario pengujian.

Selain itu, akun manajer dikonfigurasi menggunakan REQUIRE SSL. Pemeriksaan sesi koneksi menunjukkan penggunaan TLS 1.3 dengan cipher TLS_AES_128_GCM_SHA256. Percobaan koneksi tanpa TLS juga gagal dengan kode kesalahan 2061 karena mekanisme autentikasi caching_sha2_password membutuhkan koneksi aman atau mekanisme pertukaran password menggunakan RSA.

Pengujian tambahan dilakukan dengan menonaktifkan TLS melalui parameter `--ssl-mode=DISABLED` dan mengaktifkan opsi `--get-server-public-key` untuk memungkinkan pertukaran password menggunakan mekanisme RSA. Hasil pengujian menunjukkan bahwa koneksi akun `lt_manager_demo` tetap ditolak oleh MySQL dengan kode kesalahan 1045 (Access Denied).

Hasil tersebut, bersama keberhasilan autentikasi menggunakan TLS 1.3 dan konfigurasi REQUIRE SSL pada akun, memperkuat bukti penerapan kewajiban koneksi terenkripsi pada akun Manajer Operasional.

### Hasil Pengujian RBAC Manajer Operasional

| ID | Skenario Pengujian | Hasil yang Diharapkan | Hasil Aktual | Status |
|---|---|---|---|---|
| RBAC-01 | Login akun manajer | Berhasil | Login berhasil | PASS |
| RBAC-02 | Verifikasi default role | Role manajer aktif | lt_role_manager aktif | PASS |
| RBAC-03 | SELECT view laporan | Diizinkan | Lima baris ditampilkan | PASS |
| RBAC-04 | SELECT tabel shipments | Ditolak | Error 1142 | PASS |
| RBAC-05 | SELECT tabel shipper_addresses | Ditolak | Error 1142 | PASS |
| RBAC-06 | SELECT tabel log_audit | Ditolak | Error 1142 | PASS |
| RBAC-07 | UPDATE tabel shipments | Ditolak | Error 1142 | PASS |
| RBAC-08 | Koneksi menggunakan TLS | Berhasil | TLS 1.3 aktif | PASS |
| RBAC-09 | Koneksi tanpa TLS | Ditolak | Error 2061 | PASS |
| RBAC-10 | Koneksi tanpa TLS dengan pertukaran kunci RSA | Ditolak | Error 1045 | PASS |

### Bukti Implementasi dan Pengujian

#### Daftar akun setelah implementasi RBAC

![Daftar akun setelah implementasi RBAC](../evidence/01_rbac/01_users_after_rbac.png)

#### Pemetaan role kepada pengguna

![Pemetaan role manajer](../evidence/01_rbac/02_roles_after_rbac.png)

#### Verifikasi hak akses manajer

![Hasil SHOW GRANTS](../evidence/01_rbac/11_manager_grants.png)

#### Autentikasi dan aktivasi role manajer

![Login dan role manajer](../evidence/01_rbac/03_manager_login_success.png)

#### Akses view laporan yang diizinkan

![Akses view laporan](../evidence/01_rbac/04_manager_view_allowed.png)

#### Penolakan akses langsung ke tabel pengiriman

![Penolakan akses shipments](../evidence/01_rbac/05_manager_shipments_denied.png)

#### Penolakan akses terhadap alamat pengirim

![Penolakan akses shipper_addresses](../evidence/01_rbac/06_manager_address_denied.png)

#### Penolakan akses terhadap audit log

![Penolakan akses log_audit](../evidence/01_rbac/07_manager_audit_denied.png)

#### Penolakan perubahan data pengiriman

![Penolakan UPDATE shipments](../evidence/01_rbac/08_manager_update_denied.png)

#### Verifikasi koneksi TLS

![Koneksi TLS aktif](../evidence/01_rbac/09_manager_tls_active.png)

#### Penolakan koneksi tanpa TLS

![Pengujian koneksi tanpa TLS](../evidence/01_rbac/10_manager_without_tls_denied.png)

#### Pengujian tambahan REQUIRE SSL

![Pengujian REQUIRE SSL dengan pertukaran kunci RSA](../evidence/01_rbac/12_manager_require_ssl_test.png)

### Pembahasan

Berdasarkan hasil implementasi dan pengujian, penerapan Role-Based Access Control pada akun Manajer Operasional berhasil membatasi hak akses pengguna sesuai kebutuhan operasionalnya.

Pengguna dapat memperoleh informasi statistik pengiriman melalui view yang telah disediakan tanpa diberikan hak akses langsung terhadap tabel transaksi, alamat pengirim, maupun audit log. Pembatasan tersebut mengurangi risiko kebocoran informasi sensitif dan perubahan data tanpa otorisasi.

Pengujian koneksi juga menunjukkan bahwa akun manajer dapat menggunakan koneksi terenkripsi melalui TLS 1.3, sedangkan percobaan koneksi tanpa TLS ditolak. Kontrol ini membantu melindungi kerahasiaan data dan kredensial selama proses komunikasi antara MySQL Client dan MySQL Server.

Seluruh sepuluh skenario pengujian RBAC Manajer Operasional menghasilkan keluaran yang sesuai dengan hasil yang diharapkan. Kode kesalahan pada pengujian negatif merupakan bukti keberhasilan mekanisme pembatasan akses, bukan kegagalan implementasi.

Meskipun demikian, pengujian masih terbatas pada akun Manajer Operasional dan dataset sampel sebanyak 1.000 baris. Verifikasi sertifikat dan identitas server TLS juga belum dilakukan secara khusus.

Bagian ini mencatat tahap historis pengujian manajer. Perkembangan admin dan staf tercatat pada bagian berikutnya.

### Implementasi RBAC Admin Sistem (Tahap Awal)

Admin Sistem dipisahkan dari akun DBA/root agar pengelolaan operasional tidak memberikan kewenangan administratif global. Role `lt_role_admin` diberikan kepada akun `lt_admin_demo@localhost` dengan `REQUIRE SSL` dan diaktifkan sebagai default role. Implementasi awal menggunakan GRANT pada objek tertentu serta column-level privilege, sesuai prinsip least privilege.

Admin dapat membaca tabel referensi, membaca atribut pengiriman yang diizinkan, membaca view laporan agregat, serta membaca audit log. Hak INSERT dan UPDATE diberikan hanya pada kolom `platform_name` dalam tabel `platforms`. Kolom alamat tujuan pada `shipments` dan alamat pengirim pada `shipper_addresses` tidak diberikan kepada admin. Tidak diberikan hak DELETE pengiriman atau audit, akses staging, maupun UPDATE status pengiriman dan master status. Hak operasional tambahan masih menunggu persetujuan aturan bisnis kelompok.

Pengujian dilakukan pada MySQL 8.4.9 lokal dengan dataset sampel 1.000 pengiriman. Autentikasi dan aktivasi role berhasil. Admin dapat membaca lima baris pengiriman dan sepuluh platform. INSERT platform uji dan UPDATE nama platform berhasil; ROLLBACK mengembalikan kondisi data, dibuktikan dengan `remaining_test_rows = 0`. Pembacaan audit log menghasilkan satu catatan. Penolakan akses tabel menggunakan kode kesalahan 1142, sedangkan penolakan kedua kolom alamat menggunakan kode kesalahan 1143. Pengujian negatif operasi tulis menggunakan `WHERE 1 = 0` agar tidak mengubah data jika kontrol ternyata salah dikonfigurasi.

Koneksi admin menggunakan TLS 1.3 dengan cipher TLS_AES_128_GCM_SHA256. Percobaan login tanpa TLS dengan opsi `--get-server-public-key` ditolak dengan kode 1045. Bersama konfigurasi `ssl_type = ANY` dan login TLS yang berhasil, hasil ini mendukung penerapan REQUIRE SSL, dengan asumsi password yang dimasukkan sama dan benar. Verifikasi sertifikat dan identitas server belum diuji.

#### Hasil Pengujian RBAC Admin Sistem

| ID | Skenario | Target | Hasil Aktual | Status |
|---|---|---|---|---|
| ADM-01 | Login dan default role | Berhasil | lt_role_admin aktif | PASS |
| ADM-02 | SELECT kolom pengiriman | Diizinkan | 5 baris | PASS |
| ADM-03 | SELECT platform | Diizinkan | 10 baris | PASS |
| ADM-04 | INSERT, UPDATE dan ROLLBACK platform | Berhasil | INSERT/UPDATE berhasil, sisa baris uji 0 | PASS |
| ADM-05 | SELECT audit log | Diizinkan | 1 baris | PASS |
| ADM-06 | DELETE audit log | Ditolak | Error 1142 | PASS |
| ADM-07 | SELECT staging | Ditolak | Error 1142 | PASS |
| ADM-08 | DELETE shipments | Ditolak | Error 1142 | PASS |
| ADM-09 | UPDATE status pengiriman | Ditolak | Error 1142 | PASS |
| ADM-10 | UPDATE master status | Ditolak | Error 1142 | PASS |
| ADM-11 | SELECT dua kolom alamat sensitif | Ditolak | Error 1143 pada kedua kolom | PASS |
| ADM-12 | Koneksi TLS | Aktif | TLS 1.3 | PASS |
| ADM-13 | Koneksi tanpa TLS dengan opsi RSA | Ditolak | Error 1045 | PASS* |

*Dengan asumsi kredensial yang digunakan sama dan benar. Status PASS menunjukkan hasil sesuai target pengujian, bukan seluruh kebutuhan Admin Sistem sudah terpenuhi.

#### Bukti Implementasi dan Pengujian Admin

**Konfigurasi akun admin dan REQUIRE SSL**

![Konfigurasi akun admin dan REQUIRE SSL](../evidence/02_admin_rbac/01_admin_user_created.png)

**Privilege role admin**

![Privilege role admin](../evidence/02_admin_rbac/02a_admin_role_grants.png)

**Pemetaan role ke akun admin**

![Pemetaan role ke akun admin](../evidence/02_admin_rbac/02b_admin_role_mapping.png)

**Privilege efektif akun admin**

![Privilege efektif akun admin](../evidence/02_admin_rbac/02c_admin_effective_grants.png)

**Login admin dan role aktif**

![Login admin dan role aktif](../evidence/02_admin_rbac/03_admin_login_success.png)

**Akses kolom pengiriman yang diizinkan**

![Akses kolom pengiriman yang diizinkan](../evidence/02_admin_rbac/04_admin_shipments_allowed.png)

**Akses master platform**

![Akses master platform](../evidence/02_admin_rbac/05_admin_master_data_allowed.png)

**INSERT platform pada transaksi uji**

![INSERT platform pada transaksi uji](../evidence/02_admin_rbac/06a_admin_master_insert_update.png)

**UPDATE platform dan ROLLBACK**

![UPDATE platform dan ROLLBACK](../evidence/02_admin_rbac/06b_admin_master_insert_update.png)

**Pembacaan audit log**

![Pembacaan audit log](../evidence/02_admin_rbac/07_admin_audit_allowed.png)

**Penolakan DELETE audit log**

![Penolakan DELETE audit log](../evidence/02_admin_rbac/08_admin_audit_delete_denied.png)

**Penolakan SELECT staging**

![Penolakan SELECT staging](../evidence/02_admin_rbac/09_admin_staging_denied.png)

**Penolakan DELETE pengiriman**

![Penolakan DELETE pengiriman](../evidence/02_admin_rbac/10_admin_shipment_delete_denied.png)

**Penolakan UPDATE status pengiriman**

![Penolakan UPDATE status pengiriman](../evidence/02_admin_rbac/11_admin_status_update_denied.png)

**Penolakan UPDATE master status**

![Penolakan UPDATE master status](../evidence/02_admin_rbac/12_admin_status_master_denied.png)

**Penolakan akses kedua kolom alamat**

![Penolakan akses kedua kolom alamat](../evidence/02_admin_rbac/13_admin_sensitive_columns_denied.png)

**TLS 1.3 pada sesi admin**

![TLS 1.3 pada sesi admin](../evidence/02_admin_rbac/14_admin_tls_active.png)

**Penolakan login tanpa TLS**

![Penolakan login tanpa TLS](../evidence/02_admin_rbac/15_admin_without_tls_denied.png)

#### Pembahasan dan keterbatasan

Kontrol tingkat tabel dan kolom telah membedakan kewenangan admin operasional dari manajer. Hak akses admin pada view agregat dan master selain platform tercatat pada GRANT, tetapi belum semuanya diuji secara terpisah. Uji DDL dan pengelolaan akun tidak termasuk 13 skenario ini. Pada tahap historis admin ini, pembatasan akses tingkat baris dan kontrol keamanan lainnya belum lengkap. Perkembangan staf tercatat di bawah. Pengujian saat ini tidak membuktikan keamanan seluruh sistem atau skala satu juta baris.

### Validasi lingkungan MySQL 8.0.46 dan RBAC Staf Cabang/Gudang (tahap baca)

Pengujian kompatibilitas dilakukan pada Windows dengan instance MySQL 8.0.46, port 3307, direktori data C:/mysql80/data, terpisah dari MySQL 8.4.9 port 3306. Kedua service terlihat aktif. Koneksi root pada instance baru menggunakan TLS 1.3 (TLS_AES_256_GCM_SHA384). Impor sampel 1.000 baris menghasilkan 1.000 AWB unik, tanpa warning impor; pemeriksaan orphan FK pada hasil normalisasi menunjukkan seluruh nilai nol. `local_infile` dikembalikan ke OFF. Bukti GRANT manajer dan admin tersedia pada instance baru, tetapi uji fungsional lengkap kedua aktor belum diulang pada 8.0.46.

Rancangan staf menambah tabel `user_branch_access` dengan PK gabungan (`session_identity`, `branch_id`) dan FK ke `branches.branch_id`. Akun demo Jakarta dan Palembang dipetakan ke cabang asal JKT dan PLM. Cakupan awal hanya akses baca, tanpa alamat dan tanpa perubahan status. Baseline sampel: JKT 68 dan PLM 64 pengiriman.

Restricted view `v_staff_shipments` menimbulkan Error 1143 pada kolom `delivery_status_id` meskipun GRANT kolom definer tercatat. Error direproduksi pada 8.4.9 dan 8.0.46 di Windows. Akar penyebab internal belum diketahui; tidak diklaim sebagai bug versi tertentu. Alternatif `sp_staff_get_shipments` dengan `SQL SECURITY DEFINER` memakai akun definer khusus yang dibuat terkunci oleh skrip 08. Procedure membaca enam atribut hasil, menggunakan pemetaan identitas `USER()` dengan perbandingan biner, dan membatasi cabang asal. Parameter cabang hanya mempersempit cakupan; NULL tidak menghilangkan pemeriksaan identitas. Asumsi keamanan: akun demo lokal langsung, tanpa akun anonim, proxy atau koneksi bersama. Tidak ada dynamic SQL. Pada 8.0.46, role staf akhirnya hanya memiliki EXECUTE procedure (selain USAGE), setelah SELECT view dicabut.

| Skenario pada MySQL 8.0.46 | Target | Bukti aktual | Status |
|---|---|---|---|
| Login dan aktivasi role JKT | Akun JKT, role staf aktif | Sesuai | PASS |
| Restricted view awal | Akses JKT | Error 1143 | FAIL (jalur lama) |
| CALL dengan JKT | 68 baris | 68 baris, baris terlihat JKT | PASS |
| CALL dengan PLM oleh JKT | Kosong | Empty set | PASS |
| CALL dengan NULL oleh JKT | 68 baris | 68 baris, baris terlihat JKT | PASS |
| GRANT final | EXECUTE procedure, tanpa SELECT view | Sesuai | PASS konfigurasi |
| Regresi JKT setelah REVOKE (NULL) | 68 AWB JKT | 68 AWB unik, seluruhnya JKT | PASS |
| Akses view lama, shipments, mapping, staging, audit (JKT) | Ditolak | Error 1142 | PASS |
| Procedure cabang lama (JKT/PLM) | Ditolak | Error 1370 | PASS |
| UPDATE/DELETE dan alamat (JKT) | Ditolak | Error 1142 | PASS |
| Login PLM dan role | Aktif | Identitas dan role sesuai | PASS |
| CALL PLM oleh PLM | 64 AWB PLM | 64 AWB unik, seluruhnya PLM | PASS |
| CALL JKT oleh PLM | Kosong | Empty set | PASS |
| CALL NULL oleh PLM | 64 AWB PLM | 64 AWB unik, seluruhnya PLM | PASS |
| Akses shipments dan mapping (PLM) | Ditolak | Error 1142 | PASS |
| TLS kedua staf | Aktif | TLSv1.3, TLS_AES_256_GCM_SHA384 | PASS |
| PLM tanpa TLS, opsi RSA | Ditolak | Error 1045 | PASS* |
| Definer terkunci dan privilege minimum | Y; SELECT kolom dan EXECUTE | Sesuai | PASS |

*Dengan asumsi password sama dan benar pada percobaan tanpa TLS. REQUIRE SSL membuktikan kebijakan enkripsi, bukan verifikasi sertifikat/identitas server.

Log final JKT dan PLM telah diperiksa baris demi baris: CALL NULL JKT menghasilkan 68 AWB unik JKT, CALL PLM dan NULL oleh PLM masing-masing menghasilkan 64 AWB unik PLM, dan CALL JKT oleh PLM kosong. Pengujian tahap baca cabang asal pada 8.0.46 sesuai target. Screenshot historis `03_staff_rbac/06_staff_jkt_allowed.png` sebenarnya menunjukkan Error 1143, bukan bukti akses berhasil. Akses tulis staf dan cakupan cabang tujuan belum diterapkan. Hasil kurir, shipper, hashing aplikasi, SQL injection, enkripsi dan audit pada tahap berikutnya dicatat pada bagian masing-masing di bawah. Sampel 1.000 baris tidak membuktikan kapasitas satu juta baris.

#### Bukti utama

![04_mysql80_environment](../evidence/04_mysql80_environment/04_mysql80_environment.png)

![05_mysql80_tls](../evidence/04_mysql80_environment/05_mysql80_tls.png)

![04_mysql80_normalized_data](../evidence/05_mysql80_staff_rbac/04_mysql80_normalized_data.png)

![05_mysql80_referential_integrity](../evidence/05_mysql80_staff_rbac/05_mysql80_referential_integrity.png)

![11_mysql80_staff_branch_baseline](../evidence/05_mysql80_staff_rbac/11_mysql80_staff_branch_baseline.png)

![14_mysql80_staff_definer_grants](../evidence/05_mysql80_staff_rbac/14_mysql80_staff_definer_grants.png)

![16_mysql80_staff_view_error](../evidence/05_mysql80_staff_rbac/16_mysql80_staff_view_error.png)

![17_mysql80_staff_secure_procedure](../evidence/05_mysql80_staff_rbac/17_mysql80_staff_secure_procedure.png)

![18a_mysql80_staff_jkt_procedure_allowed](../evidence/05_mysql80_staff_rbac/18a_mysql80_staff_jkt_procedure_allowed.png)

![18b_mysql80_staff_jkt_procedure_allowed](../evidence/05_mysql80_staff_rbac/18b_mysql80_staff_jkt_procedure_allowed.png)

![19_mysql80_staff_jkt_cross_branch_denied](../evidence/05_mysql80_staff_rbac/19_mysql80_staff_jkt_cross_branch_denied.png)

![20a_mysql80_staff_jkt_null_filter](../evidence/05_mysql80_staff_rbac/20a_mysql80_staff_jkt_null_filter.png)

![20b_mysql80_staff_jkt_null_filter](../evidence/05_mysql80_staff_rbac/20b_mysql80_staff_jkt_null_filter.png)

![21_mysql80_staff_final_grants](../evidence/05_mysql80_staff_rbac/21_mysql80_staff_final_grants.png)

#### Bukti regresi dan validasi final staf

![22_mysql80_staff_account_security](../evidence/05_mysql80_staff_rbac/22_mysql80_staff_account_security.png)

![23_mysql80_staff_final_definer_grants](../evidence/05_mysql80_staff_rbac/23_mysql80_staff_final_definer_grants.png)

![24a_mysql80_staff_jkt_after_revoke](../evidence/05_mysql80_staff_rbac/24a_mysql80_staff_jkt_after_revoke.png)

![24b_mysql80_staff_jkt_after_revoke](../evidence/05_mysql80_staff_rbac/24b_mysql80_staff_jkt_after_revoke.png)

![25_mysql80_staff_old_view_denied](../evidence/05_mysql80_staff_rbac/25_mysql80_staff_old_view_denied.png)

![26_mysql80_staff_direct_access_denied](../evidence/05_mysql80_staff_rbac/26_mysql80_staff_direct_access_denied.png)

![27_mysql80_staff_old_procedure_denied](../evidence/05_mysql80_staff_rbac/27_mysql80_staff_old_procedure_denied.png)

![28_mysql80_staff_write_denied](../evidence/05_mysql80_staff_rbac/28_mysql80_staff_write_denied.png)

![29_mysql80_staff_sensitive_data_denied](../evidence/05_mysql80_staff_rbac/29_mysql80_staff_sensitive_data_denied.png)

![30_mysql80_staff_jkt_tls](../evidence/05_mysql80_staff_rbac/30_mysql80_staff_jkt_tls.png)

![31_mysql80_staff_plm_login](../evidence/05_mysql80_staff_rbac/31_mysql80_staff_plm_login.png)

![32a_mysql80_staff_plm_allowed](../evidence/05_mysql80_staff_rbac/32a_mysql80_staff_plm_allowed.png)

![32b_mysql80_staff_plm_allowed](../evidence/05_mysql80_staff_rbac/32b_mysql80_staff_plm_allowed.png)

![33_mysql80_staff_plm_cross_branch_denied](../evidence/05_mysql80_staff_rbac/33_mysql80_staff_plm_cross_branch_denied.png)

![34a_mysql80_staff_plm_null_filter](../evidence/05_mysql80_staff_rbac/34a_mysql80_staff_plm_null_filter.png)

![34b_mysql80_staff_plm_null_filter](../evidence/05_mysql80_staff_rbac/34b_mysql80_staff_plm_null_filter.png)

![35_mysql80_staff_plm_direct_access_denied](../evidence/05_mysql80_staff_rbac/35_mysql80_staff_plm_direct_access_denied.png)

![36_mysql80_staff_plm_tls](../evidence/05_mysql80_staff_rbac/36_mysql80_staff_plm_tls.png)

![37_mysql80_staff_plm_without_tls_denied](../evidence/05_mysql80_staff_rbac/37_mysql80_staff_plm_without_tls_denied.png)

Log lengkap: [JKT](../evidence/05_mysql80_staff_rbac/staff_jkt_final_test.txt) dan [PLM](../evidence/05_mysql80_staff_rbac/staff_plm_final_test.txt).

### Implementasi RBAC Mitra/Shipper (tahap baca)

Pada MySQL 8.0.46 Windows port 3307, skrip `09_shipper_rbac.sql` menambah `user_shipper_access` (PK gabungan session_identity dan shipper_id, FK ke shippers), dua akun demo lokal, role `lt_role_shipper`, dan definer `lt_shipper_proc_definer`. Procedure `sp_shipper_get_shipments` menggunakan SQL SECURITY DEFINER (default ini tidak selalu dicetak oleh SHOW CREATE), JOIN shipments–shipper_addresses–shippers dan pemetaan USER() dengan pencocokan biner. Parameter AWB hanya mempersempit hasil. Role memiliki EXECUTE procedure, tanpa akses langsung ke tabel. Definer memiliki SELECT kolom yang diperlukan dan EXECUTE, sesuai screenshot 05. Konfigurasi ACCOUNT LOCK dan REQUIRE SSL telah diverifikasi pada screenshot 04: kedua akun demo tidak terkunci dan ssl_type=ANY, definer terkunci.

Baseline dan pemetaan aktual: SellerA (ID 1) 33 pengiriman, contoh AWB0002515; SellerB (ID 2) 39 pengiriman, contoh AWB0000822. Pemeriksaan kedua log lengkap menemukan 72 AWB unik tanpa irisan pada CALL NULL, dengan ID/nama pemilik yang sesuai. Pengujian baca AWB sendiri menghasilkan satu baris; AWB milik pihak lain menghasilkan Empty set. Percobaan awal dengan literal placeholder AWB_MILIK_A menghasilkan Empty set dan telah dikoreksi dengan AWB aktual. Tidak ada perubahan data bisnis melalui pengujian ini.

| ID | Pengujian | Hasil aktual | Status |
|---|---|---|---|
| SHP-01 | Login A dan role | 8.0.46/3307, role aktif | PASS |
| SHP-02 | CALL NULL A | 33 AWB unik SellerA | PASS |
| SHP-03 | CALL AWB0002515 A | 1 baris milik A | PASS |
| SHP-04 | CALL AWB0000822 A | Empty set | PASS |
| SHP-05 | SELECT shipments, shippers, mapping, staging A | 1142 | PASS |
| SHP-06 | CALL procedure staf dan cabang lama A | 1370 | PASS |
| SHP-07 | UPDATE/DELETE A WHERE 1=0 | 1142 | PASS |
| SHP-08 | SELECT alamat tujuan/pengirim A | 1142 | PASS |
| SHP-09 | TLS A | TLSv1.3, TLS_AES_256_GCM_SHA384 | PASS |
| SHP-10 | Login B dan role | 8.0.46/3307, role aktif | PASS |
| SHP-11 | CALL NULL B | 39 AWB unik SellerB | PASS |
| SHP-12 | CALL AWB0000822 B | 1 baris milik B | PASS |
| SHP-13 | CALL AWB0002515 B | Empty set | PASS |
| SHP-14 | SELECT shipments/mapping dan CALL staf B | 1142/1370 | PASS |
| SHP-15 | TLS B | TLSv1.3, TLS_AES_256_GCM_SHA384 | PASS |
| SHP-16 | B tanpa TLS | 1045 | PASS dengan asumsi password sama dan benar |

Batasan: hanya akses baca dengan akun demo lokal langsung, tanpa proxy, akun anonim atau shared account. Pembuatan permintaan pengiriman, izin baca alamat sendiri, dan operasi tulis belum diterapkan. TLS REQUIRED tidak membuktikan verifikasi identitas sertifikat server. Hasil sampel 1.000 baris bukan hasil uji kapasitas 1 juta baris.

#### Bukti RBAC Shipper

![01_shipper_ownership_baseline](../evidence/06_mysql80_shipper_rbac/01_shipper_ownership_baseline.png)

![02_shipper_ownership_mapping](../evidence/06_mysql80_shipper_rbac/02_shipper_ownership_mapping.png)

![03_shipper_role_grants](../evidence/06_mysql80_shipper_rbac/03_shipper_role_grants.png)

![05_shipper_definer_grants](../evidence/06_mysql80_shipper_rbac/05_shipper_definer_grants.png)

![06_shipper_secure_procedure](../evidence/06_mysql80_shipper_rbac/06_shipper_secure_procedure.png)

![07_shipper_a_login](../evidence/06_mysql80_shipper_rbac/07_shipper_a_login.png)

![08a_shipper_a_allowed](../evidence/06_mysql80_shipper_rbac/08a_shipper_a_allowed.png)

![08b_shipper_a_allowed](../evidence/06_mysql80_shipper_rbac/08b_shipper_a_allowed.png)

![09_shipper_a_own_awb](../evidence/06_mysql80_shipper_rbac/09_shipper_a_own_awb.png)

![10_shipper_a_cross_owner_denied](../evidence/06_mysql80_shipper_rbac/10_shipper_a_cross_owner_denied.png)

![11_shipper_a_direct_access_denied](../evidence/06_mysql80_shipper_rbac/11_shipper_a_direct_access_denied.png)

![12_shipper_a_other_procedure_denied](../evidence/06_mysql80_shipper_rbac/12_shipper_a_other_procedure_denied.png)

![13_shipper_a_write_denied](../evidence/06_mysql80_shipper_rbac/13_shipper_a_write_denied.png)

![14_shipper_a_sensitive_data_denied](../evidence/06_mysql80_shipper_rbac/14_shipper_a_sensitive_data_denied.png)

![15_shipper_a_tls](../evidence/06_mysql80_shipper_rbac/15_shipper_a_tls.png)

![16_shipper_b_login](../evidence/06_mysql80_shipper_rbac/16_shipper_b_login.png)

![17a_shipper_b_allowed](../evidence/06_mysql80_shipper_rbac/17a_shipper_b_allowed.png)

![17b_shipper_b_allowed](../evidence/06_mysql80_shipper_rbac/17b_shipper_b_allowed.png)

![18_shipper_b_own_awb](../evidence/06_mysql80_shipper_rbac/18_shipper_b_own_awb.png)

![19_shipper_b_cross_owner_denied](../evidence/06_mysql80_shipper_rbac/19_shipper_b_cross_owner_denied.png)

![20_shipper_b_direct_access_denied](../evidence/06_mysql80_shipper_rbac/20_shipper_b_direct_access_denied.png)

![21_shipper_b_tls](../evidence/06_mysql80_shipper_rbac/21_shipper_b_tls.png)

![22_shipper_without_tls_denied](../evidence/06_mysql80_shipper_rbac/22_shipper_without_tls_denied.png)

Log lengkap: [Shipper A](../evidence/06_mysql80_shipper_rbac/shipper_a_test.txt) dan [Shipper B](../evidence/06_mysql80_shipper_rbac/shipper_b_test.txt).

![04_shipper_account_security](../evidence/06_mysql80_shipper_rbac/04_shipper_account_security.png)

### Implementasi RBAC Kurir (tahap baca)

Skrip `10_courier_rbac.sql` diterapkan pada MySQL 8.0.46 Windows port 3307. Tabel `courier_assignments` memiliki PK awb, FK ke shipments.awb, serta indeks (session_identity, awb). Satu AWB paling banyak memiliki satu penugasan aktif. Sepuluh AWB pertama dibagi menjadi dua kelompok sintetis, bukan data penugasan dari dataset. Role `lt_role_courier` hanya EXECUTE `sp_courier_get_shipments`; definer `lt_courier_proc_definer` terkunci, memiliki SELECT kolom minimum dan EXECUTE. Procedure memfilter USER() dan parameter AWB, tidak menampilkan alamat dan tidak memberikan izin tulis.

Baseline 1.000 pengiriman. Kurir A: AWB0000088, AWB0000115, AWB0000150, AWB0000227, AWB0000271. Kurir B: AWB0000279, AWB0000574, AWB0000576, AWB0000579, AWB0000586. AWB0000656 tidak ditugaskan. Kedua hasil CALL NULL dalam log lengkap cocok dengan pemetaan dan tidak beririsan.

| ID | Pengujian | Hasil aktual | Status |
|---|---|---|---|
| CUR-01 | Login dan role A | 8.0.46/3307, role aktif | PASS |
| CUR-02 | CALL NULL A | 5 AWB sesuai penugasan | PASS |
| CUR-03 | CALL AWB0000088 A | 1 baris | PASS |
| CUR-04 | CALL AWB0000279 A | Empty set | PASS |
| CUR-05 | CALL AWB0000656 A | Empty set | PASS |
| CUR-06 | SELECT shipments, assignment, staging, audit A | 1142 | PASS |
| CUR-07 | CALL procedure staf, shipper, cabang lama A | 1370 | PASS |
| CUR-08 | UPDATE/DELETE shipments dan UPDATE assignment A | 1142 | PASS |
| CUR-09 | SELECT alamat A | 1142 | PASS |
| CUR-10 | TLS A | TLSv1.3, TLS_AES_256_GCM_SHA384 | PASS |
| CUR-11 | Login dan role B | 8.0.46/3307, role aktif | PASS |
| CUR-12 | CALL NULL B | 5 AWB sesuai penugasan | PASS |
| CUR-13 | CALL AWB0000279 B | 1 baris | PASS |
| CUR-14 | CALL AWB0000088 B | Empty set | PASS |
| CUR-15 | SELECT shipments/assignment dan CALL shipper B | 1142/1370 | PASS |
| CUR-16 | TLS B | TLSv1.3, TLS_AES_256_GCM_SHA384 | PASS |
| CUR-17 | Login B tanpa TLS | 1045 | PASS dengan asumsi password sama dan benar |

Kesalahan input literal AWB_MILIK_A telah dikoreksi; Error 1064 akibat nama screenshot dimasukkan sebagai SQL bukan kegagalan TLS. Tidak ada hak tulis, alamat, atau penugasan ulang. Model USER() dibatasi untuk akun lokal langsung tanpa proxy, anonim atau akun bersama. Verifikasi identitas sertifikat server belum dilakukan. Validasi manajer/admin pada 8.0.46 masih diperlukan; keberhasilan lima aktor bukan klaim semua operasi bisnis terpenuhi.

#### Bukti Kurir

![01_courier_assignment_baseline](../evidence/07_mysql80_courier_rbac/01_courier_assignment_baseline.png)

![02_courier_assignment_mapping](../evidence/07_mysql80_courier_rbac/02_courier_assignment_mapping.png)

![03_courier_role_grants](../evidence/07_mysql80_courier_rbac/03_courier_role_grants.png)

![04_courier_account_security](../evidence/07_mysql80_courier_rbac/04_courier_account_security.png)

![05_courier_definer_grants](../evidence/07_mysql80_courier_rbac/05_courier_definer_grants.png)

![06_courier_secure_procedure](../evidence/07_mysql80_courier_rbac/06_courier_secure_procedure.png)

![07_courier_a_login](../evidence/07_mysql80_courier_rbac/07_courier_a_login.png)

![08_courier_a_allowed](../evidence/07_mysql80_courier_rbac/08_courier_a_allowed.png)

![09_courier_a_own_awb](../evidence/07_mysql80_courier_rbac/09_courier_a_own_awb.png)

![10_courier_a_cross_assignment_denied](../evidence/07_mysql80_courier_rbac/10_courier_a_cross_assignment_denied.png)

![11_courier_a_unassigned_denied](../evidence/07_mysql80_courier_rbac/11_courier_a_unassigned_denied.png)

![12_courier_a_direct_access_denied](../evidence/07_mysql80_courier_rbac/12_courier_a_direct_access_denied.png)

![13_courier_a_other_procedure_denied](../evidence/07_mysql80_courier_rbac/13_courier_a_other_procedure_denied.png)

![14_courier_a_write_denied](../evidence/07_mysql80_courier_rbac/14_courier_a_write_denied.png)

![15_courier_a_sensitive_data_denied](../evidence/07_mysql80_courier_rbac/15_courier_a_sensitive_data_denied.png)

![16_courier_a_tls](../evidence/07_mysql80_courier_rbac/16_courier_a_tls.png)

![17_courier_b_login](../evidence/07_mysql80_courier_rbac/17_courier_b_login.png)

![18_courier_b_allowed](../evidence/07_mysql80_courier_rbac/18_courier_b_allowed.png)

![19_courier_b_own_awb](../evidence/07_mysql80_courier_rbac/19_courier_b_own_awb.png)

![20_courier_b_cross_assignment_denied](../evidence/07_mysql80_courier_rbac/20_courier_b_cross_assignment_denied.png)

![21_courier_b_direct_access_denied](../evidence/07_mysql80_courier_rbac/21_courier_b_direct_access_denied.png)

![22_courier_b_tls](../evidence/07_mysql80_courier_rbac/22_courier_b_tls.png)

![23_courier_without_tls_denied](../evidence/07_mysql80_courier_rbac/23_courier_without_tls_denied.png)

Log lengkap: [Kurir A](../evidence/07_mysql80_courier_rbac/courier_a_test.txt) dan [Kurir B](../evidence/07_mysql80_courier_rbac/courier_b_test.txt).

### Alternatif demonstrasi lokal Argon2id dan SQL injection (belum diuji pada server)

Skrip `11_auth_demo.sql` menyiapkan schema terisolasi `logitrack_security_demo`, tabel `app_users`, akun lokal `lt_auth_demo` REQUIRE SSL dengan SELECT/INSERT terbatas pada tabel demo. Program `security/demo/auth_security_demo.py` menggunakan Argon2id (m=19456 KiB, t=2, p=1) dan MySQL Connector/Python prepared cursor. Password sintetis dibuat acak di memori; hanya hash dengan salt yang disimpan. Uji login benar/salah, username tidak dikenal, input SQL-like literal, perbedaan salt, TLS dan penolakan akses database bisnis. Tidak ada password asli atau hash lengkap dalam log. Ini proof of concept, bukan autentikasi aplikasi LogiTrack terintegrasi atau pengganti autentikasi native MySQL. Hasil aktual menunggu eksekusi. Referensi: https://cheatsheetseries.owasp.org/cheatsheets/Password_Storage_Cheat_Sheet.html dan https://dev.mysql.com/doc/connector-python/en/connector-python-api-mysqlcursorprepared.html.

### Pengujian keamanan tambahan oleh anggota kelompok (macOS)

Sumber: arsip `test.zip` yang diterima dari anggota kelompok, tangkapan layar bertanggal 8 Desember 2026. Bukti ini merupakan pengujian tim, **bukan** eksekusi pada Windows Arif port 3307. Versi MySQL 8.0.46 terlihat pada login manajer untuk audit; demo TLS mengarah ke 127.0.0.1:3306. Versi/port tidak tampak pada setiap screenshot lainnya. Skrip asli teman belum disertakan. Lihat [indeks dan batasan bukti](team_evidence_review.md).

#### Password hashing aplikasi

Demo `01_password_hashing_test.py --mode standalone` menggunakan backend `pbkdf2-sha256-stdlib`. Ringkasan enam skenario PASS:

| ID | Skenario | Hasil aktual | Status |
|---|---|---|---|
| HASH-01 | Penyimpanan hash | PBKDF2-SHA256, panjang 93 | PASS demo |
| HASH-02 | Salt berbeda untuk password identik | hash1 != hash2 | PASS demo |
| HASH-03 | Password benar | True | PASS demo |
| HASH-04 | Password salah | False | PASS demo |
| HASH-05 | Hash kosong/rusak | Seluruhnya ditolak | PASS demo |
| HASH-06 | Audit tabel demo | Dua akun, plaintext tidak ditemukan menurut program | PASS demo |

Bukti MySQL terpisah menunjukkan `logistik_db.app_users` berisi dua akun uji staff dan courier, `hash_algorithm=pbkdf2-sha256`, prefiks iterasi 600000, panjang hash 93 dan prefiks salt berbeda. DDL memperlihatkan app_user_id, username unik, role_name (ENUM lima aktor), password_hash, hash_algorithm, is_active, created_at. Ini bukti penyimpanan hash, bukan bukti login aplikasi yang terintegrasi dengan MySQL/RBAC. Argon2id pada skrip alternatif Arif belum diuji, tidak boleh diklaim sebagai algoritma yang digunakan oleh teman. OWASP mencantumkan PBKDF2-HMAC-SHA256 dengan 600.000 iterasi; kesesuaian detail HMAC, salt, dan verifikasi perlu diperiksa dari source asli.

![Enam pengujian hashing standalone](../evidence/08_team_password_hashing/01_pbkdf2_standalone_6_tests.jpeg)
![Struktur app_users pada MySQL anggota kelompok](../evidence/08_team_password_hashing/02_app_users_ddl.jpeg)
![Dua hash pada app_users; perintah yang mengandung password demo disamarkan](../evidence/08_team_password_hashing/03_mysql_stored_hashes_redacted.jpeg)

#### Pencegahan SQL Injection

Program `02_sql_injection_test.py --mode demo-sqlite` dijalankan pada tiga baris data sampel. Hasil:

| ID | Skenario | Hasil aktual | Status |
|---|---|---|---|
| SQLI-01 | AWB valid, parameterized | 1 baris | PASS demo |
| SQLI-02 | Kontrol query rentan | 3 baris bocor pada demo | PASS kontrol pembanding |
| SQLI-03 | Parameterized query, tautology | 0 baris | PASS demo |
| SQLI-04 | Parameterized query, UNION | 0 baris | PASS demo |
| SQLI-05 | Validator regex AWB | 4/4 input ditolak | PASS demo |
| SQLI-06 | Stacked query | 0 baris, tabel tetap 3 baris | PASS demo |

SQLI-02 adalah demonstrasi kerentanan yang disengaja, bukan keberhasilan proteksi pada query tersebut. Hasil ini mendukung konsep parameterized query dan validasi, belum membuktikan driver MySQL, server prepared statement, atau seluruh endpoint aplikasi LogiTrack aman.

![Hasil enam skenario SQL injection pada SQLite](../evidence/09_team_sqli/01_sqlite_sqli_6_tests.jpeg)

#### Enkripsi data tersimpan

Output `10_encryption_at_rest.sql` menunjukkan mode `aes-256-cbc`, dua AWB sampel dengan IV berbeda dan ciphertext sepanjang 48 serta 32 byte. Dekripsi dengan kunci yang benar cocok dengan nilai asli (2/2, kecocokan_persis=1), satu percobaan kunci salah menghasilkan NULL, serta uji IV berbeda menghasilkan ciphertext berbeda (1). Nilai alamat pada salinan bukti disamarkan, indikator kecocokan tetap terlihat. Output menunjukkan warning (1 pada salah satu perintah, 3 pada operasi dengan dua duplikat); detail warning tidak tersedia.

![Penetapan variabel kunci; nilai kunci tidak ditampilkan](../evidence/10_team_encryption_at_rest/01_key_setup_redacted.jpeg)
![Bukti hasil AES-CBC, IV dan dekripsi](../evidence/10_team_encryption_at_rest/02_aes_cbc_results_redacted.jpeg)

Ini demonstrasi enkripsi tingkat data; struktur penyimpanan ciphertext belum terlihat, nilai plaintext masih muncul sebagai pembanding, `default_table_encryption=OFF`, `daemon_keyring_proxy_plugin=ACTIVE` tidak membuktikan tablespace terenkripsi. Belum ada bukti seluruh alamat, staging, backup atau file database terenkripsi maupun pengelolaan kunci yang aman. AES-CBC tidak memberikan autentikasi ciphertext; untuk produksi gunakan authenticated encryption (misalnya AES-GCM) dengan manajemen kunci terpisah. NULL pada satu kunci salah bukan jaminan semua kunci salah ditolak (AES_DECRYPT dapat mengembalikan data tidak valid non-NULL).

#### Enkripsi komunikasi (TLS)

Pada target TCP 127.0.0.1:3306 anggota kelompok, akun `lt_manager_demo` menggunakan `caching_sha2_password`, `tls_requirement=ANY`. Server memperlihatkan TLSv1.2/TLSv1.3 dan `require_secure_transport=OFF`. Login dengan TLS menghasilkan TLSv1.3, cipher TLS_AES_256_GCM_SHA384. Login tanpa TLS dengan opsi RSA ditolak Error 1045 (asumsi password benar). TLS-04 VERIFY_CA tidak dijalankan karena file CA tidak ditemukan. Tidak ada klaim validasi identitas server atau TLS wajib global. Bukti ini melengkapi uji TLS akun lainnya pada Windows, bukan pengganti seluruh regresi RBAC.

![Bukti TLS manajer pada TCP dan status verifikasi CA](../evidence/11_team_tls/01_tls_manager_tcp.jpeg)

#### Audit dan logging

Output `12_audit_logging.sql` pada macOS menunjukkan tiga trigger AFTER pada shipments: `trg_audit_shipments_insert`, `trg_audit_shipments_delivery_status`, `trg_audit_shipments_delete`. Trigger mencatat USER() sebagai identitas sesi dan CURRENT_USER() sebagai effective definer dalam keterangan. UPDATE dicatat jika delivery_status_id berubah secara null-safe. Trigger dijalankan sebagai root@localhost pada lingkungan teman.

| Skenario | Hasil yang terlihat | Status |
|---|---|---|
| INSERT AWB9999998 | Audit ID 5, INSERT | Terbukti |
| UPDATE status AWB9999998 | Audit ID 6, NULL menjadi 9 | Terbukti |
| DELETE AWB9999998 | Audit ID 8, DELETE | Terbukti |
| UPDATE log_audit oleh manager | Error 1142 | Terbukti |
| DELETE log_audit oleh manager | Error 1142 | Terbukti |
| Rollback dan pengujian aktor non-root | Tidak terlihat | Belum terverifikasi |

Pada tiga baris audit yang terlihat, pelaku dan definer sama-sama root@localhost. Bukti tidak membuktikan atribusi non-root, audit pickup/semua UPDATE, pencatatan operasi gagal atau ketahanan terhadap DBA. Pengujian penolakan manipulasi oleh manajer dilakukan melalui Unix socket; tidak dipakai sebagai bukti TLS TCP.

![Daftar tiga trigger audit](../evidence/12_team_audit/01_audit_trigger_list.jpeg)
![Definisi trigger perubahan status](../evidence/12_team_audit/04_audit_update_definition.jpeg)
![Definisi INSERT/DELETE dan tiga baris audit](../evidence/12_team_audit/02_audit_insert_delete_and_log.jpeg)
![Penolakan UPDATE dan DELETE audit oleh manajer](../evidence/12_team_audit/03_audit_manager_tamper_denied.jpeg)

#### Kesimpulan dan batasan integrasi

Kelima aspek keamanan memiliki bukti kelompok pada cakupan demonstrasi. Bukti tambahan tidak membuktikan migrasi SQL teman telah diterapkan pada Windows port 3307. Skrip sumber pengujian tim tidak tersedia dalam paket pengumpulan ini. Keterbatasan reproduksibilitas tersebut dicatat sebagai pekerjaan lanjutan, bukan syarat pengumpulan dokumentasi saat ini. Skrip `11_auth_demo.sql`, `auth_security_demo.py`, dan `requirements-auth.txt` tetap disimpan sebagai alternatif Argon2id + MySQL prepared statement yang belum dieksekusi berdasarkan arsip ini. Tidak ada modifikasi data atau server dilakukan saat penggabungan bukti.

Referensi teknis:
- OWASP Password Storage Cheat Sheet: https://cheatsheetseries.owasp.org/cheatsheets/Password_Storage_Cheat_Sheet.html
- MySQL encryption functions: https://dev.mysql.com/doc/refman/8.0/en/encryption-functions.html
- MySQL InnoDB encryption: https://dev.mysql.com/doc/refman/8.0/en/innodb-data-encryption.html
- MySQL encrypted connections: https://dev.mysql.com/doc/refman/8.0/en/using-encrypted-connections.html

