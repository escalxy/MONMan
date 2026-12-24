# Verifikasi test/calculators_test.dart

**Status: analyze dan test TIDAK dijalankan** (flutter/dart tidak ada di PATH). Hanya tinjauan statis + hitung tangan.

## Simbol yang dipakai
- `DepositCalculator.fixedDeposit/recurringDeposit`, `InvestmentCalculator.sip/lumpsum/ppf`, `GrowthResult` (invested, maturity, returns, tax, netInterest, netMaturity), `GstCalculator.compute`, `PtkpStatus` (.ptkp, .label), `PphDuaSatuCalculator.compute`, `PphDuaSatuResult` (biayaJabatan, penghasilanNetto, ptkp, pkp, pphTahunan, pphBulanan, takeHomeBulanan, effectiveRatePct): `lib/core/calculators.dart`.
- `TaxSummary`, `TaxLine` (totalTax, afterTax, effectiveRatePct, marginalRatePct): `lib/core/world_tax.dart`.
- `Money` (const Money(paise), Money.zero, fromRupees, +, *, ==): `lib/core/money.dart`. Package: `xpenc`.

## Hitung tangan (TK/0, PTKP 54 jt; bj = min(5% bruto, 6 jt))
- bruto 120 jt: PKP 60 jt, pajak 3.000.000. +1 Rp: 3.000.000,15 → 3.000.000. +100: 3.000.015.
- bruto 310 jt: PKP 250 jt, pajak 3 jt + 190 jt×15% = 31.500.000. +100: 31.500.025.
- bruto 360 jt: PKP 300 jt, 31,5 jt + 50 jt×25% = 44.000.000.
- bruto 560 jt: PKP 500 jt, 31,5 jt + 62,5 jt = 94.000.000. +100: 94.000.030.
- bruto 5,06 M: PKP 5 M, 94 jt + 4,5 M×30% = 1.444.000.000. +100: +35.
- PTKP berbeda pada bruto 120 jt (netto 114 jt): K/0 55,5 jt→2.775.000; TK/3 46,5 jt→2.325.000; K/1 51 jt→2.550.000; K/3 42 jt→2.100.000.
- bulanan: 3.000.000/12 = 250.000; take-home 10.000.000 − 250.000 = 9.750.000.
- PPN: 11% × 1.000.000 = 110.000; ekstrak 1.110.000×100/111 = 1.000.000; 12% → 120.000/1.120.000; 1001 paise ×11% = 110,11 → 110; 50 paise ×11% = 5,5 → 6; 1111×100/111 = 1000,9 → 1001, pajak 110.
- FD pajak: 4.147.782 × 20% = 829.556,4 → 829.556.

## Temuan lib/ (tidak diubah)
- Tidak ada TER (tarif efektif rata-rata, PMK 168/2023) di lib/; PPh 21 hanya tahunan progresif, bulanan = tahunan ÷ 12. Tidak ada tes TER.
- `PphDuaSatuResult` tidak punya `marginalRatePct`; hanya `TaxSummary` (world_tax.dart) yang punya, dan tidak dipakai PPh 21.
- Tidak ada konstanta tarif PPN default; layar memakai preset 11/12 dan default '11'. `GstCalculator` masih bernama lama.
- Biaya jabatan tidak memperhitungkan iuran pensiun/JHT; PTKP dan tarif sesuai aturan resmi.
- `world_tax.dart` masih berisi dokumentasi lama dan fungsi privat tak terpakai (`_m`, `_slabTax`, `_marginal`).

## Perintah untuk pengguna
`flutter pub get && flutter analyze test/calculators_test.dart && flutter test test/calculators_test.dart`, lalu `flutter test` penuh.
