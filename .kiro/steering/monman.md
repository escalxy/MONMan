---
inclusion: always
---

# Panduan Pengembangan: MONMan (Indonesia Money Manager)

Dokumen ini adalah aturan wajib saat memodifikasi basis kode XPENC menjadi **MONMan**—aplikasi pengelola keuangan pribadi 100% offline yang dirancang khusus untuk pengguna Indonesia.

## 1. Aturan Utama (Strict Constraints)
* **JANGAN Ubah Desain UI/UX:** Desain, tema, warna, tata letak, tipografi, dan komponen UI bawaan sudah sangat bagus. Saat menyesuaikan fitur atau menambah modul Indonesia, **wajib** gunakan ulang komponen/widget dan gaya desain yang sudah ada.
* **Identitas & Rebranding:** Nama aplikasi adalah **MONMan**. Gunakan nama ini untuk judul aplikasi, layar *About*, dan nama paket jika diperlukan.
* **Pertahankan Lisensi & Atribusi Asli:** File `LICENSE` asli serta kredit kepada pembuat basis kode asli (*XPENC oleh Yash Patil / ExoSynk Labs*) **wajib** dipertahankan di halaman *About* dan `README.md`.
* **Offline-First:** Jangan menambahkan dependensi atau panggilan API eksternal yang merusak prinsip 100% *offline* aplikasi ini.

## 2. Fokus Penuh Indonesia (Remove Non-ID Clutter)
* **Hapus / Sembunyikan Preset Negara Lain:** Karena MONMan dikhususkan untuk Indonesia, hapus atau nonaktifkan preset pajak, istilah keuangan, dan kalkulator khusus negara lain (India seperti PPF/CGST/SGST, US, UK, Jerman) agar aplikasi terasa ramping, bersih, dan 100% lokal.
* **Bahasa & Format:** Gunakan Bahasa Indonesia yang natural dan mudah dipahami. Set default mata uang ke **IDR (`Rp`)** dengan pemisah ribuan titik tanpa desimal `,00`.

## 3. Spesifikasi Fitur Keuangan Indonesia
* **Pajak Penghasilan (PPh 21):** Gunakan aturan PPh 21 Indonesia (PTKP, tarif progresif UU HPP, dan TER).
* **Pajak Konsumsi (PPN):** Sederhanakan kalkulator GST menjadi kalkulator **PPN** tunggal yang persentasenya bisa disesuaikan.
* **Deposito (FD) & Tabungan Berjangka (RD):** Sertakan opsi potongan **pajak bunga final 20%** otomatis.
* **Pinjaman (Loan):** Sediakan pilihan perhitungan **Bunga Flat** (umum untuk kredit kendaraan/KTA) selain bunga efektif/anuitas (umum untuk KPR).
* **Kategori & Transaksi Lokal:** Gunakan template kategori khas Indonesia (makan/warteg/ojol, kos/kontrakan, BPJS, iuran RT/RW, zakat/sedekah) serta siapkan struktur agar mudah mengenali format notifikasi/struk bank & e-wallet Indonesia.

## 4. Standar Kode
* Lakukan perubahan secara bertahap dan aman agar tidak merusak logika SQLite maupun navigasi inti yang sudah berjalan.
* Ikuti pola *state management* dan struktur folder bawaan proyek.