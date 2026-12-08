-- ============================================================================
-- 10_encryption_at_rest.sql
-- LogiTrack Database Security | Bagian 3.3: Enkripsi Data at Rest (R-04)
-- DBMS: MySQL 8.0 / 8.4
-- Prasyarat: 01_ddl.sql .. 05_views_procs_triggers.sql sudah dijalankan.
--
-- KEAMANAN KUNCI (WAJIB DIBACA):
--   1. JANGAN menulis kunci enkripsi asli di file SQL yang akan di-commit ke Git.
--   2. Setel kunci hanya pada sesi lokal sebelum menjalankan blok uji:
--        SET @enc_key = '<ISI_KUNCI_LOKAL_MIN_32_KARAKTER>';
--        SET @wrong_key = '<KUNCI_SALAH_UNTUK_UJI_NEGATIF>';
--   3. Tutup/redaksi nilai @enc_key jika mengambil screenshot terminal.
-- ============================================================================

USE logistik_db;

-- Tabel terisolasi agar skema SHIPMENTS (Bab III) dan column-level grant
-- milik role Admin (07_admin_rbac.sql) tetap utuh tanpa perubahan.
CREATE TABLE IF NOT EXISTS shipment_address_encrypted (
  awb              VARCHAR(20) NOT NULL,
  dest_addr_iv     VARBINARY(16) NOT NULL,
  dest_addr_cipher VARBINARY(512) NOT NULL,
  updated_at       TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT pk_shipment_addr_enc PRIMARY KEY (awb),
  CONSTRAINT fk_shipment_addr_enc_awb
    FOREIGN KEY (awb) REFERENCES SHIPMENTS (awb)
    ON UPDATE CASCADE ON DELETE CASCADE
) ENGINE=InnoDB;

-- Pastikan mode enkripsi AES-256-CBC aktif pada sesi ini (membutuhkan IV 16 byte)
SET SESSION block_encryption_mode = 'aes-256-cbc';

-- Validasi agar pengujian tidak dijalankan dengan @enc_key NULL
-- Ganti nilai ini secara interaktif di sesi MySQL lokal Anda (JANGAN commit kunci asli!)
SET @enc_key   = COALESCE(@enc_key, 'DEMO_LOCAL_KEY_CHANGE_BEFORE_RUN_32B');
SET @wrong_key = 'WRONG_KEY_FOR_NEGATIVE_TEST_ONLY_32B';

-- Ambil 2 AWB sampel dari SHIPMENTS untuk pengujian
SET @sample_awb_1 = (SELECT awb FROM SHIPMENTS ORDER BY awb ASC LIMIT 1);
SET @sample_awb_2 = (SELECT awb FROM SHIPMENTS ORDER BY awb ASC LIMIT 1 OFFSET 1);

-- Siapkan kunci turunan 256-bit (32 byte biner) dengan SHA-256
-- dan IV acak 16 byte unik per baris menggunakan RANDOM_BYTES(16)
INSERT INTO shipment_address_encrypted (awb, dest_addr_iv, dest_addr_cipher)
SELECT
  sh.awb,
  @iv := RANDOM_BYTES(16),
  AES_ENCRYPT(sh.destination_address, UNHEX(SHA2(@enc_key, 256)), @iv)
FROM SHIPMENTS sh
WHERE sh.awb IN (@sample_awb_1, @sample_awb_2)
ON DUPLICATE KEY UPDATE
  dest_addr_iv     = VALUES(dest_addr_iv),
  dest_addr_cipher = VALUES(dest_addr_cipher);

-- ----------------------------------------------------------------------------
-- ENC-01: Verifikasi ciphertext mentah tidak terbaca sebagai plaintext
-- ----------------------------------------------------------------------------
SELECT
  awb,
  HEX(dest_addr_iv) AS iv_hex,
  LEFT(HEX(dest_addr_cipher), 64) AS cipher_hex_preview,
  OCTET_LENGTH(dest_addr_cipher) AS cipher_bytes
FROM shipment_address_encrypted
WHERE awb IN (@sample_awb_1, @sample_awb_2);

-- ----------------------------------------------------------------------------
-- ENC-02: Dekripsi menggunakan kunci & IV yang valid mengembalikan alamat asli
-- ----------------------------------------------------------------------------
SELECT
  e.awb,
  sh.destination_address AS plaintext_asli,
  CAST(
    AES_DECRYPT(e.dest_addr_cipher, UNHEX(SHA2(@enc_key, 256)), e.dest_addr_iv)
    AS CHAR CHARACTER SET utf8mb4
  ) COLLATE utf8mb4_unicode_ci AS hasil_dekripsi_valid,
  (sh.destination_address = (
    CAST(
      AES_DECRYPT(e.dest_addr_cipher, UNHEX(SHA2(@enc_key, 256)), e.dest_addr_iv)
      AS CHAR CHARACTER SET utf8mb4
    ) COLLATE utf8mb4_unicode_ci
  )) AS kecocokan_persis
FROM shipment_address_encrypted e
INNER JOIN SHIPMENTS sh ON sh.awb = e.awb
WHERE e.awb IN (@sample_awb_1, @sample_awb_2);

-- ----------------------------------------------------------------------------
-- ENC-03: Uji negatif - Dekripsi dengan kunci salah harus gagal (NULL)
-- ----------------------------------------------------------------------------
SELECT
  e.awb,
  AES_DECRYPT(e.dest_addr_cipher, UNHEX(SHA2(@wrong_key, 256)), e.dest_addr_iv) AS hasil_kunci_salah
FROM shipment_address_encrypted e
WHERE e.awb = @sample_awb_1;

-- ----------------------------------------------------------------------------
-- ENC-04: Dua enkripsi atas plaintext identik menghasilkan ciphertext berbeda
--         karena IV acak unik (mencegah pola plaintext bocor di ciphertext)
-- ----------------------------------------------------------------------------
SET @same_plaintext = 'Jl. Sudirman Kav. 52, Jakarta Selatan';
SET @iv_a = RANDOM_BYTES(16);
SET @iv_b = RANDOM_BYTES(16);
SET @cipher_a = AES_ENCRYPT(@same_plaintext, UNHEX(SHA2(@enc_key, 256)), @iv_a);
SET @cipher_b = AES_ENCRYPT(@same_plaintext, UNHEX(SHA2(@enc_key, 256)), @iv_b);

SELECT
  LEFT(HEX(@cipher_a), 48) AS cipher_a_preview,
  LEFT(HEX(@cipher_b), 48) AS cipher_b_preview,
  (@cipher_a <> @cipher_b) AS ciphertext_berbeda_karena_iv_unik;

-- ----------------------------------------------------------------------------
-- ENC-05: Audit kesiapan enkripsi tingkat server / tablespace InnoDB
-- Catatan: InnoDB Transparent Data Encryption (ENCRYPTION='Y') membutuhkan
--          plugin/komponen keyring aktif (mis. component_keyring_file).
-- ----------------------------------------------------------------------------
SHOW VARIABLES LIKE 'block_encryption_mode';
SHOW VARIABLES LIKE 'default_table_encryption';
SELECT PLUGIN_NAME, PLUGIN_STATUS, PLUGIN_TYPE
FROM INFORMATION_SCHEMA.PLUGINS
WHERE PLUGIN_NAME LIKE '%keyring%';

-- Opsional pembersihan data uji setelah screenshot diambil:
-- DELETE FROM shipment_address_encrypted WHERE awb IN (@sample_awb_1, @sample_awb_2);
