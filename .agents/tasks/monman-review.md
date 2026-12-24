# Pajak bunga final deposito dan bunga flat pinjaman

Kalkulator Deposito/Tabungan Berjangka sekarang memotong pajak bunga final 20% secara default (`taxWithholding = true`) dan menampilkan pajak, bunga bersih, dan nilai jatuh tempo bersih. Kalkulator Pinjaman mendapat pilihan "Jenis bunga" (efektif/anuitas atau flat) lewat `LoanAmortization.flatSchedule`. Pada mode efektif, kode lama tidak diubah. Review ini hanya membaca kode. Sandbox reviewer tidak mengembalikan output shell, dan bukti coder menyatakan Flutter SDK tidak ada, jadi tidak ada analyze atau test yang pernah berjalan.

Watch for: (1) seluruh perubahan belum pernah dikompilasi atau diuji (confirmed, lihat bukti verifikasi); (2) widget test baru belum dijalankan dan rapuh (possible); (3) `test/calculators_test.dart` tidak bisa dikompilasi karena `IncomeTaxCalculator` sudah tidak ada di `lib` (confirmed, tidak ada di lib; sudah ada sebelum perubahan ini menurut coder), sehingga `flutter test` penuh akan gagal sampai file itu dibereskan.

**Verdict**: APPROVED

## High-level view

Pajak dihitung di `DepositCalculator` dan disimpan sebagai field `tax` di `GrowthResult`. `maturity` dan `returns` tetap bruto, jadi pemanggil lain tidak berubah. Layar hanya menampilkan `netMaturity` dan `netInterest`. Toggle memakai `CalcModeToggle` yang sudah ada, default aktif.

Bunga flat ditambahkan sebagai fungsi terpisah. Jalur efektif (`schedule`, `calculateEmi`, `amortizeFor`) tidak disentuh, dan Goals & Loans tidak memanggil `flatSchedule`. Di mode flat, bagian prepayment disembunyikan. Itu masuk akal karena bunga flat tidak turun saat pelunasan.

Tes baru mencakup pajak FD aktif dan nonaktif, RD, contoh flat Rp 12.000.000 / 12% / 12 bulan, pembulatan cicilan terakhir, dan tenor nol. Tes lama tidak diubah. Itu benar karena asersinya memakai nilai bruto yang tetap sama.

<details>
<summary>Issues (4)</summary>

1. **Belum ada verifikasi tooling (likely blocking bagi rilis, tidak memblokir review)** — jalankan `flutter pub get && flutter analyze && flutter test test/deposito_loan_flat_test.dart test/loan_amortization_test.dart test/calculations_screen_test.dart` sebelum merge.
2. **Widget test rapuh (possible)** — tes mencari teks `'Bunga flat'` dan `'Prepay every month'` lewat `tr()` tanpa inisialisasi l10n dan membandingkan semua `Text.data`. Jika l10n atau `tr` gagal di test, sesuaikan setelah dijalankan.
3. **`calculators_test.dart` tidak bisa dikompilasi (confirmed)** — merujuk `IncomeTaxCalculator`, `TaxInput`, `TaxRegime`, dan `TaxBreakdown`, yang tidak ada di `lib`. Hapus atau ganti dengan tes PPh 21 di tugas terpisah agar `flutter test` penuh bisa hijau.
4. **Tes "efektif tidak berubah" lemah (confirmed)** — hanya `closeTo(8791.59, 1)` pada EMI, dengan toleransi Rp 1. Tes ini tidak membandingkan jadwal. Jalur efektif memang tidak diubah, dan `loan_amortization_test.dart` yang sudah ada adalah jaring pengaman sebenarnya.

</details>

<details>
<summary>Details</summary>

### Pajak bunga final pada GrowthResult

`_finalInterestTax` membulatkan 20% dari bunga kotor dan mengembalikan nol jika toggle mati atau bunga tidak positif. `maturity` tetap bruto, sedangkan `netMaturity = maturity - tax`. Pemanggil lain (hanya `calculator_screen.dart` di kode produksi) tidak terpengaruh. Satu perubahan perilaku yang disengaja: kartu hasil "Maturity value" kini menampilkan angka bersih saat toggle aktif, sesuai permintaan. Kartu rincian (Bunga kotor, Pajak, Bunga bersih, Nilai jatuh tempo) memakai `CalcBreakdownCard` yang sudah ada.

### Bunga flat dan pembulatan cicilan terakhir

`flatSchedule` menghitung bunga per bulan `round(pokok × rate / 1200)` dan pokok per bulan `pokok ~/ tenor`. Cicilan terakhir mengambil sisa saldo, jadi saldo akhir tepat 0. Untuk contoh Rp 12.000.000 / 12% / 12 bulan, hasilnya cicilan Rp 1.120.000, total bunga Rp 1.440.000, dan total bayar Rp 13.440.000, sesuai tes.

Kartu "Monthly EMI" di mode flat menampilkan cicilan pertama. Jika pokok tidak habis dibagi tenor, cicilan terakhir sedikit berbeda (selisih beberapa sen). Ini dampak kecil dan wajar. Bunga bulanan dihitung dalam satuan paise lalu dibulatkan sekali, jadi total bunga adalah bunga bulanan × tenor, bukan dihitung ulang per baris.

### Tambahan UI di layar pinjaman

Selain `CalcModeToggle` "Jenis bunga", ada satu baris teks bantu kecil di bawah toggle ("Flat umum untuk kredit kendaraan/KTA..."). Teks ini memakai `Tr` dan gaya `bodySmall` yang sudah ada, jadi tidak mengubah desain secara berarti. Tidak ada dependensi atau panggilan jaringan baru.

</details>

<details>
<summary>File map</summary>

- `lib/core/calculators.dart`: `GrowthResult.tax/netInterest/netMaturity`, `kFinalInterestTaxRate`, parameter `taxWithholding`
- `lib/core/loan_amortization.dart`: `flatSchedule` baru, metode lama tidak berubah
- `lib/features/calculators/calculator_screen.dart`: toggle pajak dan kartu rincian FD/RD
- `lib/features/calculators/loan_calculator_screen.dart`: toggle Jenis bunga dan jalur flat
- `test/deposito_loan_flat_test.dart`: tes baru

Diff lengkap: `git diff` di working tree. Shell reviewer tidak mengembalikan output, jadi review ini berdasarkan pembacaan file langsung.

</details>
