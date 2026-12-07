# Pemeriksaan bukti tambahan keamanan — LogiTrack

Tanggal bukti: 8 Desember 2026. Sumber: `test.zip` dari anggota kelompok (macOS). Basis direktori: `security.zip` Arif (Windows). Arsip tim berisi 14 JPEG dan tidak berisi source SQL/Python/shell atau log TXT. Pemeriksaan dilakukan secara visual terhadap seluruh gambar, bukan eksekusi ulang. Pada paket gabungan, 11 gambar yang berbeda secara isi dipertahankan; tiga tangkapan berulang tidak digandakan. Tiga gambar disamarkan untuk melindungi password demo, variabel kunci, dan alamat sampel. Simpan arsip asli secara privat.

## Status dan kecukupan

| Kontrol | Hasil aktual | Batas bukti |
|---|---|---|
| Hashing | 6/6 PASS standalone; 2 hash PBKDF2-SHA256, 600000 iterasi, panjang 93 pada MySQL | Belum ada uji login aplikasi terintegrasi/source; bukan Argon2id |
| SQL injection | 6/6 PASS demo SQLite, 3 baris | Tidak menguji driver/server MySQL; SQLI-02 kontrol rentan |
| At rest | 2/2 dekripsi cocok, satu kunci salah NULL, IV berbeda menghasilkan ciphertext berbeda | CBC demo, warning belum diketahui, plaintext masih ada sebagai pembanding; bukan bukti enkripsi tablespace/backup |
| In transit | Manajer TLS 1.3, cipher TLS_AES_256_GCM_SHA384; non-TLS 1045 | VERIFY_CA dilewati; require_secure_transport OFF; password benar diasumsikan |
| Audit | 3 trigger, 3 log untuk AWB9999998, 2 penolakan modifikasi log oleh manajer | Root saja pada log; rollback dan atribusi non-root belum dibuktikan; UPDATE hanya delivery_status_id |

## Pemetaan sumber ke evidence

| File asli pada test.zip | File pada security/evidence | Catatan |
|---|---|---|
| `audit-log/WhatsApp Image 2026-12-08 at 4.44.04 AM.jpeg` | [12_team_audit/01_audit_trigger_list.jpeg](../evidence/12_team_audit/01_audit_trigger_list.jpeg) | Disalin tanpa perubahan |
| `audit-log/WhatsApp Image 2026-12-08 at 4.44.05 AM.jpeg` | [12_team_audit/02_audit_insert_delete_and_log.jpeg](../evidence/12_team_audit/02_audit_insert_delete_and_log.jpeg) | Disalin tanpa perubahan |
| `audit-log/WhatsApp Image 2026-12-08 at 4.44.05 AM2.jpeg` | [12_team_audit/03_audit_manager_tamper_denied.jpeg](../evidence/12_team_audit/03_audit_manager_tamper_denied.jpeg) | Disalin tanpa perubahan |
| `audit-log/WhatsApp Image 2026-12-08 at 4.44.05 AM3.jpeg` | [12_team_audit/04_audit_update_definition.jpeg](../evidence/12_team_audit/04_audit_update_definition.jpeg) | Disalin tanpa perubahan |
| `tls-in-transit/WhatsApp Image 2026-12-08 at 4.43.24 AM.jpeg` | [11_team_tls/01_tls_manager_tcp.jpeg](../evidence/11_team_tls/01_tls_manager_tcp.jpeg) | Disalin tanpa perubahan |
| `enkripsi-et-rest/WhatsApp Image 2026-12-08 at 4.43.15 AM.jpeg` | [08_team_password_hashing/03_mysql_stored_hashes_redacted.jpeg](../evidence/08_team_password_hashing/03_mysql_stored_hashes_redacted.jpeg) | Password demo dan perintah seed ditutup |
| `sqli/WhatsApp Image 2026-12-08 at 4.43.05 AM.jpeg` | [09_team_sqli/01_sqlite_sqli_6_tests.jpeg](../evidence/09_team_sqli/01_sqlite_sqli_6_tests.jpeg) | Disalin tanpa perubahan |
| `password-hashing/WhatsApp Image 2026-12-08 at 4.42.35 AM.jpeg` | [08_team_password_hashing/01_pbkdf2_standalone_6_tests.jpeg](../evidence/08_team_password_hashing/01_pbkdf2_standalone_6_tests.jpeg) | Disalin tanpa perubahan |
| `password-hashing/WhatsApp Image 2026-12-08 at 4.42.36 AM.jpeg` | [10_team_encryption_at_rest/01_key_setup_redacted.jpeg](../evidence/10_team_encryption_at_rest/01_key_setup_redacted.jpeg) | Baris kunci ditutup |
| `password-hashing/WhatsApp Image 2026-12-08 at 4.42.36 AM2.jpeg` | [10_team_encryption_at_rest/02_aes_cbc_results_redacted.jpeg](../evidence/10_team_encryption_at_rest/02_aes_cbc_results_redacted.jpeg) | Alamat sampel ditutup, indikator kecocokan tetap terlihat |
| `password-hashing/WhatsApp Image 2026-12-08 at 4.42.36 AM3.jpeg` | [08_team_password_hashing/02_app_users_ddl.jpeg](../evidence/08_team_password_hashing/02_app_users_ddl.jpeg) | Disalin tanpa perubahan |
| `password-hashing/WhatsApp Image 2026-12-08 at 4.42.37 AM.jpeg` | [08_team_password_hashing/01_pbkdf2_standalone_6_tests.jpeg](../evidence/08_team_password_hashing/01_pbkdf2_standalone_6_tests.jpeg) | Isi visual berulang; tidak disalin lagi |
| `password-hashing/WhatsApp Image 2026-12-08 at 4.42.37 AM2.jpeg` | [10_team_encryption_at_rest/01_key_setup_redacted.jpeg](../evidence/10_team_encryption_at_rest/01_key_setup_redacted.jpeg) | Isi visual berulang; tidak disalin lagi |
| `password-hashing/WhatsApp Image 2026-12-08 at 4.42.37 AM3.jpeg` | [10_team_encryption_at_rest/02_aes_cbc_results_redacted.jpeg](../evidence/10_team_encryption_at_rest/02_aes_cbc_results_redacted.jpeg) | Isi visual berulang; tidak disalin lagi |


## Daftar source yang belum tersedia (pengembangan lanjutan)

Nama berdasarkan screenshot, belum tersedia di dua ZIP:
- `demo/01_password_hashing_test.py`
- `sql/09_app_users_hashing.sql`
- `demo/02_sql_injection_test.py`
- `sql/10_encryption_at_rest.sql`
- `demo/03_tls_and_controls_test.sh`
- `sql/12_audit_logging.sql`

Jika source tersedia pada pengembangan lanjutan, sertakan konfigurasi/dependency dan instruksi menjalankan tanpa rahasia. Jangan menimpa `09_shipper_rbac.sql`, `10_courier_rbac.sql`, atau `11_auth_demo.sql`. Simpan source teman kelak di subfolder terpisah atau beri nama migrasi unik setelah review. `app_users` pada logistik_db teman berbeda dari app_users pada schema logitrack_security_demo alternatif lokal. Jangan mencampur dua rancangan tersebut tanpa keputusan tim.

## Pengembangan lanjutan (tidak menghalangi pengumpulan saat ini)

1. Gunakan screenshot gabungan untuk Bab IV 4.1/Bab V dengan label lingkungan dan batasan yang benar.
2. Jika source tersedia kelak, review DDL app_users, tabel ciphertext, warning AES dan trigger audit; sinkronkan ERD/kamus data, instalasi, backup/restore dengan Ari/Soni. Rotasi password demo yang pernah terlihat jika masih aktif. Jangan commit test.zip asli.
3. Jika rubrik meminta bukti SQL injection pada MySQL, jalankan alternatif `11_auth_demo.sql` + `auth_security_demo.py` pada schema terpisah setelah memastikan port 3307. Laporkan sebagai Argon2id/MySQL terpisah dari PBKDF2/SQLite teman, bukan hasil yang sudah lulus.
4. Jika rubrik meminta enkripsi database penuh, lengkapi bukti tablespace atau strategi penggantian plaintext serta perlindungan staging/backup. Jangan menyatakan default_table_encryption OFF sebagai keberhasilan enkripsi penuh.
5. Jika diperlukan, uji rollback dan atribusi non-root dalam database uji terpisah setelah review source audit. Validasi fungsional manager/admin pada MySQL 8.0 masih perlu; TLS CA/hostname belum diuji. Operasi tulis staf/shipper/kurir belum selesai. Bukti kelompok tidak menggantikan pengujian ini.
6. Review Git, dokumentasi, dan demo bersama tim. Arsip ini tidak menjalankan atau memigrasikan server.


**Keputusan penutupan:** paket pengumpulan difinalisasi berdasarkan bukti yang ada. Tidak ada source tim yang direkonstruksi atau diklaim tersedia. Tidak ada kewajiban menjalankan tes tambahan sebelum menyerahkan paket dokumentasi ini.
