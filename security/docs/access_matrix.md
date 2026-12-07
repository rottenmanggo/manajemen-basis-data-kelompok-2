# Matriks Hak Akses Lima Aktor — LogiTrack

PIC: Arif Dwi Febrianto | Bab IV, Subbab 4.1 | Versi 1.0 — final pengumpulan (target kebijakan dan status aktual)

## 1. Dasar rancangan

Mengacu pada Tabel 2.3 (halaman PDF 12) dan aturan bisnis (halaman PDF 13) pada CASE PROJECT MBD KEL 10.pdf. Database: `logistik_db`, MySQL 8.4.9 (pengujian awal) dan 8.0.46 port 3307 (validasi integrasi Windows), 1.000 baris sampel. Kontrol manajer dan admin tahap awal telah diuji berdasarkan bukti security.zip. Matriks berikut adalah target kebijakan, bukan daftar hak yang seluruhnya sudah diberikan.

## 2. Matriks otorisasi

| Operasi | Admin Sistem | Staf Cabang/Gudang | Kurir | Manajer Operasional | Mitra/Shipper |
|---|---|---|---|---|---|
| Baca master data | Ya | Referensi yang diperlukan | Referensi yang diperlukan | Tidak langsung | Referensi yang diperlukan |
| Kelola master data | Ya | Tidak | Tidak | Tidak | Tidak |
| Baca detail pengiriman | Semua | Cabang terkait | AWB ditugaskan | Tidak | Milik sendiri |
| Baca alamat | Sesuai kebutuhan | Cabang terkait, bila diperlukan | AWB ditugaskan, bila diperlukan | Tidak | Milik sendiri |
| Buat permintaan pengiriman | Ya | Tidak (usulan) | Tidak | Tidak | Milik sendiri melalui prosedur/API |
| Ubah status pickup | Ya | Sesuai kewenangan cabang | AWB ditugaskan | Tidak | Tidak |
| Ubah timestamp inbound/outbound cabang | Ya | Cabang terkait dan tahap terkait | Tidak (usulan) | Tidak | Tidak |
| Ubah status pengantaran | Ya | Hanya status yang diizinkan dan cabang terkait | AWB ditugaskan dan status diizinkan | Tidak | Tidak |
| Ubah status indikasi fraud | Hanya melalui otorisasi investigasi (usulan) | Tidak | Tidak (usulan) | Tidak | Tidak |
| Hapus pengiriman | Terbatas, sesuai prosedur yang disetujui | Tidak | Tidak | Tidak | Tidak |
| Baca view laporan agregat | Ya | Tidak (usulan) | Tidak | Ya | Tidak (usulan) |
| Baca audit log | Ya, read-only | Tidak | Tidak | Tidak | Tidak |
| Ubah/hapus audit log langsung | Tidak | Tidak | Tidak | Tidak | Tidak |
| Baca staging mentah | Tidak secara default | Tidak | Tidak | Tidak | Tidak |
| Kelola akun dan hak akses | Melalui mekanisme administrasi terbatas yang disetujui | Tidak | Tidak | Tidak | Tidak |
| DDL/konfigurasi global server | Tidak; khusus DBA | Tidak | Tidak | Tidak | Tidak |

Catatan: Semua akses yang tidak diberikan secara eksplisit ditolak (default deny). DBA merupakan akun administrasi infrastruktur terpisah, bukan aktor operasional keenam. Batasan admin terhadap staging, audit dan DDL adalah usulan least privilege untuk menyempurnakan deskripsi hak penuh dalam Bab II; harus disepakati tim. Tidak memberi GRANT OPTION atau hak global kepada admin aplikasi secara otomatis.

## 3. Pemetaan identitas dan mekanisme implementasi

| Aktor | Role MySQL | Pemetaan | Mekanisme | Status |
|---|---|---|---|---|
| Admin Sistem | `lt_role_admin` | Identitas akun admin | Grant eksplisit per objek dan kolom; operasi sensitif belum diberikan | Tahap awal diimplementasikan dan 13 skenario diuji |
| Staf Cabang/Gudang | `lt_role_staff` | `user_branch_access` ke `branches.branch_id` | EXECUTE `sp_staff_get_shipments`; filter identitas dan cabang asal; tanpa akses langsung ke shipments | Baca JKT/PLM dan regresi diuji di 8.0.46; tulis belum |
| Kurir | `lt_role_courier` | `courier_assignments` ke `shipments.awb` | EXECUTE `sp_courier_get_shipments` berdasarkan penugasan; baca saja | Baca 5 AWB per akun diuji di 8.0.46; tulis belum |
| Manajer Operasional | `lt_role_manager` | `lt_manager_demo@localhost` | SELECT pada `v_ringkasan_pengiriman_platform`, REQUIRE SSL | Diimplementasikan dan diuji |
| Mitra/Shipper | `lt_role_shipper` | `user_shipper_access` ke `shippers.shipper_id` | EXECUTE `sp_shipper_get_shipments` melalui relasi shipper–alamat–shipment | Baca SellerA/B diuji di 8.0.46; tulis belum |

Objek yang sudah ditambahkan: `user_branch_access`, `user_shipper_access`, `courier_assignments`. Identitas akun harus diperoleh dari sesi terautentikasi, bukan parameter yang dapat dipilih pemanggil. Jangan memberi EXECUTE pada procedure cabang lama tanpa pemeriksaan otorisasi. Pemetaan kurir untuk demo adalah data uji, karena identitas kurir tidak tersedia dalam dataset. Nama tabel dan model identitas final menunggu persetujuan Ari dan Soni. Untuk akun aplikasi, mekanisme password hashing dan identitas aplikasi terpisah dari role MySQL; bukti demo PBKDF2 dari anggota kelompok tercatat pada bagian 10.

## 4. Skenario verifikasi minimum

| Aktor | Uji positif | Uji negatif |
|---|---|---|
| Admin | Kelola data operasional yang diizinkan | DDL/global privilege dan manipulasi audit ditolak |
| Staf | Baca/ubah data yang diizinkan pada cabangnya | Cabang lain, perubahan fraud, akses staging dan DELETE ditolak |
| Kurir | Baca dan perbarui status AWB yang ditugaskan | AWB lain dan perubahan status fraud ditolak |
| Manajer | Baca view agregat | SELECT tabel pengiriman/alamat/audit dan UPDATE pengiriman ditolak |
| Shipper | Baca pengiriman sendiri; buat permintaan sesuai aturan | AWB milik pihak lain dan perubahan status ditolak |

Seluruh akun operasional direncanakan menggunakan REQUIRE SSL. Uji dengan kredensial valid pada koneksi TLS dan non-TLS; jangan menyimpan password atau kunci dalam bukti. Manajer dan admin tahap awal diuji pada 8.4.9; GRANT pada 8.0.46 tercatat tetapi uji fungsional belum diulang. CALL JKT/PLM, regresi JKT dan TLS staf telah diuji pada 8.0.46. Shipper dan Kurir A/B tahap baca diuji. Konfigurasi ACCOUNT LOCK/REQUIRE SSL keduanya diverifikasi pada screenshot 04 masing-masing.

## 5. Keputusan yang perlu dikonfirmasi dengan tim

- Apakah staf boleh membaca pengiriman dari cabang asal maupun tujuan, dan operasi apa yang boleh dilakukan pada masing-masing tahap?
- Bagaimana penugasan kurir ditentukan, termasuk bila kurir berganti selama proses pengiriman?
- Apakah mitra mewakili satu shipper, beberapa shipper, atau platform? Untuk demo diusulkan satu shipper per akun.
- Siapa yang berwenang mengeskalasi dan menyelesaikan kasus fraud? Apakah admin menjalankan fungsi investigasi atau perlu role tambahan?
- Bagaimana admin mengelola akun tanpa mendapat hak administratif global? Apakah penghapusan pengiriman diperlukan?

Setelah keputusan disetujui, sinkronkan Bab II, ERD/kamus data, skrip SQL, dan hasil pengujian Bab IV–V.

## 6. Status aktual admin (setelah pengujian)

Admin memiliki SELECT terbatas pada kolom `shipments` dan `shipper_addresses` tanpa alamat, SELECT master/audit/view agregat, INSERT dan UPDATE `platform_name`. Tidak diberi hak UPDATE status, DELETE, akses staging, DDL atau pengelolaan akun. Operasi tambahan pada matriks target belum diterapkan. Hasil 13 skenario tercatat pada `BAB_IV_4.1.md`. Tahap baca staf telah diimplementasikan hanya cabang asal, tanpa alamat, dengan dua akun demo JKT dan PLM; aturan perubahan status, cakupan cabang tujuan, dan penugasan kurir menunggu review tim.

## 7. Status aktual staf pada 8.0.46

Role staf hanya memiliki EXECUTE `sp_staff_get_shipments` setelah pencabutan SELECT view. Tiga CALL akun JKT menghasilkan 68, 0, dan 68 baris untuk parameter JKT, PLM, NULL. Regresi JKT menghasilkan 68 AWB unik JKT. PLM menghasilkan 64 AWB unik PLM pada CALL PLM dan NULL; CALL JKT kosong. Akses tabel langsung/procedure lama ditolak pada kedua akun, TLS aktif, dan percobaan PLM tanpa TLS ditolak. Mekanisme hanya untuk akun demo lokal langsung, tanpa proxy/akun anonim/shared account. Tidak ada izin tulis. Status ini bukan klaim implementasi seluruh matriks target.

## 8. Status aktual Shipper

Skrip 09 diterapkan. Akun A (SellerA, ID 1) menerima 33 AWB unik dan akun B (SellerB, ID 2) menerima 39 AWB unik. CALL AWB sendiri menghasilkan satu baris, CALL AWB pihak lain menghasilkan Empty set, CALL NULL tidak memperluas akses. Role hanya EXECUTE procedure sendiri; akses langsung dan operasi tulis yang diuji ditolak. TLS 1.3 aktif pada A/B dan login B tanpa TLS ditolak (dengan asumsi password benar). Bukti konfigurasi akun aktual tersedia (screenshot 04). Tidak ada izin membuat pengiriman atau membaca alamat. Target matriks bukan klaim implementasi penuh.

## 9. Status aktual Kurir

Skrip 10 menambah `courier_assignments` dengan PK awb, FK ke shipments.awb, session_identity dan indeks (session_identity, awb). Dua akun demo lokal masing-masing menerima lima AWB yang berbeda. Data ini sintetis, bukan data kurir asli. Procedure hanya baca sesuai penugasan, tanpa alamat, dengan filter AWB opsional. Aturan perubahan status, alamat dan penugasan ulang belum disepakati; tidak ada izin tulis. Diterapkan dan 17 skenario diuji pada 8.0.46: masing-masing lima AWB sesuai pemetaan, akses silang dan AWB tidak ditugaskan kosong, akses langsung dan operasi tulis yang diuji ditolak, TLS aktif; login B tanpa TLS ditolak (asumsi password benar).


## 10. Bukti kontrol tambahan dari anggota kelompok (macOS)

- Password aplikasi: PBKDF2-SHA256 (600.000 iterasi), 6/6 PASS standalone dan dua hash tersimpan di `logistik_db.app_users` milik teman. Tidak membuktikan pemetaan role aplikasi ke role MySQL. Tabel memiliki role_name untuk lima aktor; tidak ada bukti GRANT/privilege aplikasi dari screenshot.
- SQL Injection: 6/6 PASS pada demo SQLite, bukan koneksi MySQL. Tidak mengubah matriks otorisasi MySQL.
- TLS: manajer menggunakan TCP TLS 1.3 dan non-TLS ditolak (asumsi kredensial benar). `require_secure_transport=OFF`, VERIFY_CA belum diuji; hasil tidak membuktikan konfigurasi seluruh akun pada macOS.
- Audit: manajer ditolak UPDATE dan DELETE log_audit (1142); tiga trigger dan log INSERT/status UPDATE/DELETE terlihat pada server teman. Hak root berbeda dari hak admin operasional; atribusi non-root belum diuji.
- Enkripsi: bukti AES-256-CBC dua sampel; tidak memberikan izin dekripsi baru kepada aktor manapun.

Status lokal dan status tim dibedakan. Tidak ada perubahan GRANT, role, tabel bisnis atau data lokal dari penggabungan arsip. Lihat [pemeriksaan bukti tim](team_evidence_review.md).

## Penutupan pengumpulan

Matriks ini merupakan versi final dokumentasi untuk pengumpulan 8 Desember 2026. Hak yang masih berupa usulan tidak dianggap telah diberikan. Bukti pengujian tim tersedia pada [ringkasan final](RINGKASAN_KEAMANAN_FINAL.md). Penyelarasan operasi tulis dan pengujian integrasi yang belum terbukti dicatat sebagai pengembangan selanjutnya.
