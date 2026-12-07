# Spesifikasi data bersih untuk import (Adiel -> Soni)

File: clean/combined_clean.csv (1.000.000 baris + header), UTF-8, koma,
teks bertanda kutip jika berisi koma. Sampel: clean/sample_1000.csv.
Sumber: raw/combined.csv (1.519.204 baris, 519.204 duplikat identik dibuang).

| Kolom | Tipe usulan | Catatan |
|---|---|---|
| AWB | VARCHAR(10) | unik, pola AWB+7 digit |
| Shipper | VARCHAR(8) | 30 nilai unik |
| Shipper_Address | VARCHAR(45) | 150 nilai unik |
| Customer_Platform | VARCHAR(11) | 10 nilai unik |
| Payment_Method | VARCHAR(7) | 2 nilai unik |
| Origin_Branch / Destination_Branch | CHAR(3) | 15 kode |
| Destination_Address | VARCHAR(45) | 150 nilai unik |
| Requested_Pickup_Date / Actual_Pickup_Date | DATE | tanpa NULL |
| Pickup_Status | VARCHAR(18) | 5 nilai unik |
| Pickup_Delay_Days | TINYINT | bulat 0-5, tanpa NULL |
| 4 kolom waktu | DATETIME(6) | sel kosong = NULL (bermakna, jangan diisi) |
| Delivery_Status | VARCHAR(29) | 28 nilai unik, termasuk teks 'N/A' (menunggu keputusan) |
| source_row | INT | nomor baris di raw/combined.csv, keterlacakan |

Tipe adalah usulan; keputusan final ada di Soni/Ari.
Sel kosong di CSV = NULL. Teks 'N/A' = nilai asli, bukan NULL.
Dedup: kemunculan pertama dipertahankan; daftar baris dibuang di
clean/combined_duplicates_removed.csv.