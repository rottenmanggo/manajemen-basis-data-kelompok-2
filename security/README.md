# LogiTrack — Paket final Database Security

**8 Desember 2026 | PIC Arif Dwi Febrianto**

Paket ini siap diserahkan sebagai dokumentasi hasil pengujian akademik berdasarkan bukti yang sudah tersedia. Bukan installer tunggal atau pernyataan seluruh kontrol telah terintegrasi pada satu server. Tidak perlu menjalankan ulang skrip pada database yang telah berisi pekerjaan.

## Dokumen untuk diserahkan

- [Ringkasan final (Bab IV dan Bab V)](docs/RINGKASAN_KEAMANAN_FINAL.md) — mulai dari sini.
- [BAB IV 4.1 lengkap dan bukti](docs/BAB_IV_4.1.md).
- [Matriks akses](docs/access_matrix.md) dan [analisis risiko](docs/risk_analysis.md).
- [Asal dan batasan bukti anggota tim](docs/team_evidence_review.md).

## Isi dan penggunaan skrip

`sql/00_security_baseline.sql` adalah pemeriksaan awal. Pada instalasi baru yang terpisah, setelah skrip bisnis 01–05 dan data sampel berhasil disiapkan, gunakan urutan `06_roles_users.sql`, `07_admin_rbac.sql`, `08_staff_rbac.sql`, `08b_staff_secure_procedure.sql`, `09_shipper_rbac.sql`, `10_courier_rbac.sql`. Untuk 08b, cabut SELECT pada view staf lama secara manual sebagai root **setelah** uji procedure positif/negatif berhasil, sesuai komentar dalam file. Skrip dibuat untuk nama tabel pada Windows; verifikasi kompatibilitas konfigurasi dan nama tabel pada lingkungan lain. Jangan menjalankan ulang skrip DDL atau TRUNCATE di database yang sedang dipakai. Jangan memasukkan password hasil CREATE USER ke log atau Git.

`sql/11_auth_demo.sql`, `demo/auth_security_demo.py` dan `demo/requirements-auth.txt` adalah alternatif lokal Argon2id/MySQL prepared statement yang belum diuji pada server; bukan source PBKDF2/SQLite tim. Source asli demonstrasi tambahan tidak terdapat dalam paket. Tidak ada pengujian tambahan yang diwajibkan untuk penyerahan dokumen saat ini; reproduksi penuh merupakan pekerjaan lanjutan.

## Penyerahan dan demo

Ekstrak folder `security/` di root repository kelompok. Simpan salinan direktori sebelumnya terlebih dahulu. Serahkan ringkasan dan BAB IV 4.1 kepada penanggung jawab laporan; gunakan ringkasan sebagai dasar Bab V. Untuk demo, gunakan akun yang sudah tersedia pada server port 3307 dan tunjukkan pembatasan akses yang telah diuji; gunakan screenshot untuk kontrol tambahan tim. Jangan menjalankan skrip instalasi ulang untuk presentasi.

Sebelum commit, periksa sendiri perubahan dan bukti untuk kredensial, kunci, alamat pribadi, file lokal serta data yang tidak boleh dibagikan. Bukti tim yang diketahui memuat rahasia telah disamarkan dalam arsip gabungan, tetapi paket ini bukan audit DLP menyeluruh. Jangan commit test.zip asli, password, backup, dataset atau virtual environment. Jika password yang pernah terlihat masih aktif, rotasi atau nonaktifkan akun tersebut. Tidak ada perubahan database atau push GitHub dilakukan saat finalisasi.
