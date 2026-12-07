# EDA Awal – Profiling Kualitas Data LogiTrack

**Disusun oleh:** Adiel Zinio Putra Saragih (Data Engineer)
**Sumber angka:** `profiling_combined_clean.txt` (data bersih, 1.000.000 baris)
**Catatan batas:** dokumen ini hanya profiling kualitas data. Visualisasi dan insight bisnis adalah bagian Anugerah.

---

## 1. Gambaran dataset

- Dataset: Data Logistic Indonesia (Kaggle), 17 kolom asli.
- `logistics_dataset_100k.csv` adalah **100.000 baris pertama** `combined.csv` (identik di seluruh kolom).
- `combined.csv` berisi **1.519.204 baris**, tetapi hanya **1.000.000 AWB unik**.
- 419.204 AWB muncul 2–3 kali. Seluruh duplikatnya **identik di 17 kolom (0 konflik)**.
- Aturan dedup: pertahankan kemunculan pertama. Hasil: **1.000.000 baris** (519.204 baris dibuang, dicatat di `combined_duplicates_removed.csv`).
- Rentang `Requested_Pickup_Date`: 1 Jan 2025 s/d 30 Des 2025. Milestone terakhir tercatat 15 Jan 2026.

## 2. Kualitas data (data bersih)

- Tidak ada NULL di 13 kolom.
- NULL hanya pada 4 kolom milestone:

| Kolom | NULL |
|---|---:|
| Inbound_Origin_Time | 90.124 |
| Outbound_Origin_Time | 90.124 |
| Inbound_Dest_Time | 170.124 |
| Outbound_Dest_Time | 290.124 |

- Pola ketersediaan milestone hanya 4 macam: `0000`, `1100`, `1110`, `1111`. Tidak ada "lubang". NULL bermakna "proses belum terjadi" dan **tidak diisi**.
- 0 pelanggaran pada: pola AWB (`AWB` + 7 digit), format tanggal/waktu, `Pickup_Delay_Days` = selisih tanggal pickup, urutan milestone.
- `Pickup_Delay_Days` bulat 0–5, tanpa NULL. Kolom waktu memiliki mikrodetik (perlu `DATETIME(6)`).

## 3. Distribusi pokok

| Aspek | Temuan |
|---|---|
| Pickup_Status | `picked` 909.876 (90,99%), `shipment not ready` 60.140 (6,01%), `reschedule pickup`, `cancel order`, `pickup failed` masing-masing sekitar 1% |
| Pickup_Delay_Days | 0, 1, 2 hari masing-masing sekitar 31% (total 94,0%). 3–5 hari total sekitar 6,0% |
| Payment_Method | COD 49,97%, Non-COD 50,03% |
| Delivery_Status | 28 nilai unik. `diterima`, `dalam pengiriman`, `sukses pengiriman` masing-masing sekitar 20%. `N/A` 91.561 (9,16%) |
| Shipper, platform, cabang | Sangat merata: 30 shipper (±3,3% tiap shipper), 10 platform (±10%), 15 cabang (±6,7%) |
| Alamat | 150 alamat unik untuk shipper dan 150 untuk tujuan (himpunannya sama) |

## 4. Temuan yang perlu perhatian tim

1. **`N/A` di `Delivery_Status` adalah teks, bukan NULL.** PRD §2.5 menulis 9.190 NULL (pada file 100k), padahal isinya teks `N/A` yang diubah pandas menjadi NULL secara otomatis. Karena itu status unik = 28 (bukan 27). *Perlu keputusan Ari/Soni: disimpan sebagai baris status, atau diubah ke NULL.*
2. **Shipper tidak menentukan alamat maupun platform.** Tiap shipper muncul dengan 150 alamat dan 10 platform. *Perlu dipertimbangkan Ari untuk desain `shipper_addresses`.*
3. **Alamat menentukan cabang.** Tiap alamat hanya terkait 1 cabang (berlaku untuk alamat shipper dan alamat tujuan).
4. **Himpunan alamat shipper = alamat tujuan** (150 alamat yang sama).

## 5. Anomali (dicatat, tidak diperbaiki)

- `Actual_Pickup_Date` selalu terisi, termasuk untuk status `cancel order` dan `pickup failed`.
- 1.437 baris berstatus `N/A` tetapi keempat milestone-nya lengkap (pola `1111`). Seluruh `N/A` lain bertepatan dengan pola `0000`.
- `Origin_Branch` = `Destination_Branch` pada 66.705 baris (6,67%).

## 6. Catatan metode

- Semua kolom dibaca sebagai teks (AWB tidak berubah menjadi angka). Hanya sel kosong yang dianggap NULL.
- Sebaran nilai sangat seragam, sehingga data **tampak seragam**. Ini observasi, bukan kesimpulan tentang asal data.
- Angka di dokumen ini dihitung dari data bersih (1.000.000 baris), bukan dari `combined.csv` mentah.
