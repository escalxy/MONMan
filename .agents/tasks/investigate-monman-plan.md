# Laporan Investigasi: MONMan (fork dari XPENC)

> **Ringkasan Eksekutif**  
> Repositori ini adalah aplikasi Flutter offline-first yang sudah sangat matang dengan infrastruktur yang baik. Semua 5 area yang diminta bisa dikerjakan dengan **edit file yang sudah ada** (tidak perlu membangun dari nol), kecuali template kategori Indonesia dan PPh 21 yang memerlukan file baru. Pekerjaan terbesar adalah (1) membersihkan kalkulator pajak US/UK/Jerman, (2) mengganti default currency dari INR ke IDR, dan (3) menambahkan pola bank Indonesia ke parser SMS yang sudah ada.

---

## Area 1: Rebranding ke MONMan

### 1a. `pubspec.yaml` — **HIGH PRIORITY** — EDIT EXISTING

**Path absolut:** `/mnt/3ca89aca-c38d-4d08-ab39-5c28b2422851/KiroProject/MONMan/pubspec.yaml`

**Perubahan yang diperlukan:**
- Baris `name: xpenc` → `name: monman`
- Baris `description:` → sesuaikan untuk MONMan

**Catatan penting:** `name:` di pubspec adalah Flutter/Dart *package name*, digunakan oleh semua baris `import 'package:xpenc/...'` di seluruh `test/`. Mengubahnya memerlukan batch-rename **±60 file test**. Rekomendasi: ubah dulu display name di tempat lain (AppInfo, strings.xml, Info.plist) dan lakukan rename package ini **terakhir** sebagai satu batch commit terpisah.

---

### 1b. `lib/core/branding/app_info.dart` — **HIGH PRIORITY** — EDIT EXISTING

**Path absolut:** `/mnt/3ca89aca-c38d-4d08-ab39-5c28b2422851/KiroProject/MONMan/lib/core/branding/app_info.dart`

**Perubahan yang diperlukan:**
```dart
// SEBELUM
static const name = 'XPENC';
static const tagline = 'Money, tracked honestly.';
static const developer = 'Yash Patil';
// ...

// SESUDAH
static const name = 'MONMan';
static const tagline = 'Kelola keuanganmu, offline & privat.';
// developer, copyright, labsName, labsUrl, githubUrl, repoUrl
// WAJIB DIPERTAHANKAN sebagai atribusi asli
```

**Atribusi yang HARUS tetap ada (tidak boleh dihapus sesuai aturan):**
- `static const developer = 'Yash Patil';`
- `static const copyright = '© 2026 Yash Patil';`
- `static const labsName = 'ExoSynk Labs';`
- `static const labsUrl = 'https://exosynk.com/exosynk-labs';`
- `static const repoUrl = 'https://github.com/PATILYASHH/XPENC';`

**Field yang perlu diganti untuk MONMan:**
- `name`, `tagline`, `description`
- `packageId` → `'com.monman.app'` (jika package ID Android baru diperlukan)
- `playStoreUrl`, `playStoreMarketUrl`, `fdroidUrl` → URL baru MONMan
- `websiteUrl` → domain MONMan
- `shareText` → gunakan `name` dinamis (sudah digunakan `$name` di field `shareText`)
- `instagramHandle`, `instagramUrl`, `whatsappChannelUrl`, `redditHandle`, `redditUrl` → akun media sosial MONMan
- `feedbackEmail`, `personalEmail` → email MONMan

---

### 1c. `android/app/src/main/res/values/strings.xml` — **HIGH PRIORITY** — EDIT EXISTING

**Path absolut:** `/mnt/3ca89aca-c38d-4d08-ab39-5c28b2422851/KiroProject/MONMan/android/app/src/main/res/values/strings.xml`

**Perubahan:**
```xml
<!-- SEBELUM -->
<string name="app_name">XPENC</string>
<!-- SESUDAH -->
<string name="app_name">MONMan</string>
```

Ini adalah satu-satunya tempat label launcher Android didefinisikan (AndroidManifest menunjuk ke `@string/app_name`).

---

### 1d. `ios/Runner/Info.plist` — **HIGH PRIORITY** — EDIT EXISTING

**Path absolut:** `/mnt/3ca89aca-c38d-4d08-ab39-5c28b2422851/KiroProject/MONMan/ios/Runner/Info.plist`

**Perubahan:**
```xml
<!-- SEBELUM -->
<key>CFBundleDisplayName</key>
<string>XPENC</string>
<key>CFBundleName</key>
<string>xpenc</string>
<!-- SESUDAH -->
<key>CFBundleDisplayName</key>
<string>MONMan</string>
<key>CFBundleName</key>
<string>monman</string>
```

---

### 1e. `android/app/build.gradle.kts` — **MEDIUM PRIORITY** — EDIT EXISTING

**Path absolut:** `/mnt/3ca89aca-c38d-4d08-ab39-5c28b2422851/KiroProject/MONMan/android/app/build.gradle.kts`

**Perubahan:**
```kotlin
// SEBELUM
namespace = "com.yash.xpenc"
applicationId = "com.yash.xpenc"
val smsCapture = dartDefines["XPENC_SMS"] == "on"

// SESUDAH
namespace = "com.monman.app"
applicationId = "com.monman.app"
val smsCapture = dartDefines["MONMAN_SMS"] == "on"
```

Catatan: `applicationId` adalah identitas permanen di Play Store. Jika aplikasi belum pernah diterbitkan ke Play sebagai MONMan, bebas ganti. Jika ini adalah fork internal tanpa Play Store, bisa menggunakan ID apapun.

---

### 1f. `lib/features/about/about_screen.dart` — **MEDIUM PRIORITY** — EDIT EXISTING

**Path absolut:** `/mnt/3ca89aca-c38d-4d08-ab39-5c28b2422851/KiroProject/MONMan/lib/features/about/about_screen.dart`

**Perubahan:** Dua string hardcoded `'Share XPENC'` perlu diganti ke `tr('Share {0}', [AppInfo.name])`. Semua field lainnya sudah menggunakan `AppInfo.*` sehingga otomatis ikut berubah saat `app_info.dart` diperbarui.

Catatan: Blok `_PoweredByTag` ("Powered by ExoSynk Labs") dan `_LinkTile` untuk source code PATILYASHH/XPENC **HARUS dipertahankan** sesuai aturan atribusi.

---

### 1g. `lib/features/onboarding/onboarding_screen.dart` — **MEDIUM PRIORITY** — EDIT EXISTING

**Path absolut:** `/mnt/3ca89aca-c38d-4d08-ab39-5c28b2422851/KiroProject/MONMan/lib/features/onboarding/onboarding_screen.dart`

**Perubahan:** String hardcoded seperti:
- `'Are you new to XPENC?'` → `tr('Are you new to {0}?', [AppInfo.name])`  
- `'Skip the tour, and restore a backup if I have one.'` → oke, tidak ada nama
- `'Built and maintained by Yash Patil (PATILYASHH).'` → **pertahankan** (atribusi)
- `'XPENC is ready whenever you are.'` → `tr('{0} is ready whenever you are.', [AppInfo.name])`

---

### 1h. `web/manifest.json` — **LOW PRIORITY** — EDIT EXISTING

**Path absolut:** `/mnt/3ca89aca-c38d-4d08-ab39-5c28b2422851/KiroProject/MONMan/web/manifest.json`

**Perubahan:** `"name": "XPENC"` dan `"short_name": "XPENC"` → `"MONMan"`. Relevan hanya jika MONMan akan diterbitkan sebagai PWA.

---

### 1i. `lib/core/branding/brand_mark.dart` — **LOW PRIORITY** — EDIT EXISTING

**Path absolut:** `/mnt/3ca89aca-c38d-4d08-ab39-5c28b2422851/KiroProject/MONMan/lib/core/branding/brand_mark.dart`

Logo saat ini adalah bentuk "X" yang digambar secara programatik (squircle + dua bar menyilang). `BrandWordmark` sudah menggunakan `AppInfo.name` sehingga wordmark-nya otomatis berubah ke "MONMan". Perubahan ikon (X → M) adalah pekerjaan desain custom, bukan scripting sederhana — bisa ditunda.

---

### 1j. File l10n (de.json, hi.json, ja.json, ru.json) — **LOW PRIORITY** — EDIT EXISTING

**Path absolut:**
- `/mnt/3ca89aca-c38d-4d08-ab39-5c28b2422851/KiroProject/MONMan/assets/l10n/de.json`
- `/mnt/3ca89aca-c38d-4d08-ab39-5c28b2422851/KiroProject/MONMan/assets/l10n/hi.json`
- `/mnt/3ca89aca-c38d-4d08-ab39-5c28b2422851/KiroProject/MONMan/assets/l10n/ja.json`
- `/mnt/3ca89aca-c38d-4d08-ab39-5c28b2422851/KiroProject/MONMan/assets/l10n/ru.json`

File-file ini adalah terjemahan bahasa asing. Karena MONMan difokuskan ke Indonesia, file ini bisa dihapus atau dibiarkan (tidak memblokir build). String yang menyebut "XPENC" di dalamnya (ada puluhan di `bn.json`) perlu diganti jika bahasa tersebut akan tetap digunakan. Untuk phase pertama, LOW priority.

---

## Area 2: Hapus/Sembunyikan Preset Pajak Negara Lain

### 2a. `lib/core/world_tax.dart` — **HIGH PRIORITY** — EDIT EXISTING

**Path absolut:** `/mnt/3ca89aca-c38d-4d08-ab39-5c28b2422851/KiroProject/MONMan/lib/core/world_tax.dart`

**Isi saat ini:** Tiga kelas lengkap: `UsTaxCalculator` (pajak federal AS 2025), `UkTaxCalculator` (National Insurance UK), `GermanyTaxCalculator` (Einkommensteuer 2025). Juga berisi kelas pendukung `TaxLine`, `TaxSummary`.

**Perubahan yang diperlukan:**
- Hapus class `UsTaxCalculator`, `UkTaxCalculator`, `GermanyTaxCalculator` beserta semua formula-nya
- Pertahankan `TaxLine`, `TaxSummary`, dan helper functions `_m`, `_slabTax`, `_marginal` karena digunakan oleh PPh 21 Indonesia yang akan dibuat

---

### 2b. `lib/features/calculators/world_tax_bodies.dart` — **HIGH PRIORITY** — EDIT EXISTING

**Path absolut:** `/mnt/3ca89aca-c38d-4d08-ab39-5c28b2422851/KiroProject/MONMan/lib/features/calculators/world_tax_bodies.dart`

**Isi saat ini:** Enum `TaxCountry` dengan 4 nilai (`india`, `us`, `uk`, `germany`), plus widget `UsTaxBody`, `UkTaxBody`, `GermanyTaxBody`, dan `TaxSummaryView`.

**Perubahan:**
- Ubah `TaxCountry` enum untuk memiliki hanya `indonesia` (ganti `india`)
- Hapus class `UsTaxBody`, `UkTaxBody`, `GermanyTaxBody`
- Pertahankan `TaxSummaryView` karena strukturnya bisa dipakai ulang untuk PPh 21

---

### 2c. `lib/features/calculators/tax_calculator_screen.dart` — **HIGH PRIORITY** — EDIT EXISTING

**Path absolut:** `/mnt/3ca89aca-c38d-4d08-ab39-5c28b2422851/KiroProject/MONMan/lib/features/calculators/tax_calculator_screen.dart`

**Isi saat ini:** Dropdown negara + switch-case ke 4 country bodies. `_IndiaTaxBody` sudah ada (India, 80C/80D/HRA/Section 24b, dll — semua terminologi India).

**Perubahan:**
- Hapus dropdown negara (tidak perlu jika hanya ada Indonesia)
- Ganti `_IndiaTaxBody` → `_IndonesiaTaxBody` (PPh 21 TER/progresif, PTKP, dll)
- Hapus switch-case untuk US/UK/Germany

---

### 2d. `lib/features/calculators/calculator_kind.dart` — **HIGH PRIORITY** — EDIT EXISTING

**Path absolut:** `/mnt/3ca89aca-c38d-4d08-ab39-5c28b2422851/KiroProject/MONMan/lib/features/calculators/calculator_kind.dart`

**Perubahan:**
```dart
// SEBELUM
bool indiaToolsFor(String currencyCode) => currencyCode == 'INR';
// subtitle untuk incomeTax: 'India, US, UK & Germany'

// SESUDAH
bool indonesiaToolsFor(String currencyCode) => currencyCode == 'IDR';
// subtitle untuk incomeTax: 'PPh 21 & PPN'
```

Karena `indiaToolsFor` mengontrol tampil/tidaknya PPF dan GST, fungsi ini perlu diubah ke `indonesiaToolsFor` agar kalkulator PPN dan PPh 21 tampil untuk pengguna IDR.

---

### 2e. `lib/core/calculators.dart` — **MEDIUM PRIORITY** — EDIT EXISTING

**Path absolut:** `/mnt/3ca89aca-c38d-4d08-ab39-5c28b2422851/KiroProject/MONMan/lib/core/calculators.dart`

**Isi saat ini:**
- `DepositCalculator` (FD/RD) → **pertahankan**, relevan untuk deposito Indonesia
- `InvestmentCalculator` (SIP/Lumpsum/PPF) → SIP dan Lumpsum pertahankan; PPF-nya ganti dengan fitur deposito berjangka Indonesia
- `GstCalculator` → **pertahankan**, rename ke `PpnCalculator` atau biarkan dengan nama yang sama karena logika matematisnya identik (persentase configurable)
- `IncomeTaxCalculator` (India: Section 80C, 80D, HRA, old/new regime) → **ganti** dengan `PphDuaSatuCalculator` (PTKP, TER, tarif progresif UU HPP)

**Enum yang perlu diubah:**
- `TaxRegime { newRegime, oldRegime }` → hapus atau ganti
- `TaxpayerAge { below60, senior, superSenior }` → sesuaikan dengan PTKP Indonesia (K/0, K/1, K/2, K/3, TK/0, dll)

---

### 2f. `lib/features/calculators/calculator_screen.dart` — **MEDIUM PRIORITY** — EDIT EXISTING

**Path absolut:** `/mnt/3ca89aca-c38d-4d08-ab39-5c28b2422851/KiroProject/MONMan/lib/features/calculators/calculator_screen.dart`

**Isi saat ini:**
- `formatInr(Money m)` → hardcoded pakai `kDefaultCurrency` (INR/₹). Setelah default diubah ke IDR, fungsi ini akan otomatis pakai Rp.
- `GstCalculatorScreen` dengan rates hardcoded `[3, 5, 12, 18, 28, 40]` → ubah ke satu rate PPN yang bisa disesuaikan (11%, 12% dari 2025, dll)
- `PpfCalculatorScreen` → ubah ke kalkulator Deposito Berjangka atau Tabungan Berjangka Indonesia

---

### 2g. `test/world_tax_test.dart` — **MEDIUM PRIORITY** — EDIT EXISTING

**Path absolut:** `/mnt/3ca89aca-c38d-4d08-ab39-5c28b2422851/KiroProject/MONMan/test/world_tax_test.dart`

Test untuk kalkulator pajak US/UK/Jerman. Setelah kelas-kelas itu dihapus, test ini harus diperbarui untuk menguji `PphDuaSatuCalculator` Indonesia.

---

## Area 3: Mata Uang Default IDR (Rp)

### 3a. `lib/core/currency.dart` — **HIGH PRIORITY** — EDIT EXISTING

**Path absolut:** `/mnt/3ca89aca-c38d-4d08-ab39-5c28b2422851/KiroProject/MONMan/lib/core/currency.dart`

**Perubahan utama:**
```dart
// SEBELUM
const Currency kDefaultCurrency = Currency('INR', '₹', 'Indian Rupee');

// SESUDAH
const Currency kDefaultCurrency = Currency('IDR', 'Rp', 'Indonesian Rupiah', decimalDigits: 0);
```

**Penting:** IDR di `kCurrencies` list saat ini adalah:
```dart
Currency('IDR', 'Rp', 'Indonesian Rupiah'),
```
Tanpa `decimalDigits: 0` → akan menampilkan `Rp 50.000,00`. Perlu ditambahkan `decimalDigits: 0` di entry ini dan di `kDefaultCurrency`.

**Dampak lain dari perubahan ini:**
- `currencyForCode(null)` dan `currencyForCode('ZZZ')` → mengembalikan IDR (saat ini INR)
- `indiaToolsFor(MoneyFormat.currency.code)` akan mengembalikan `false` (IDR ≠ INR), menyembunyikan PPF dan GST — **ini yang kita inginkan** setelah diganti ke `indonesiaToolsFor`
- Semua test yang bergantung pada `kDefaultCurrency` mengembalikan `'INR'` atau symbol `'₹'` perlu diperbarui (ada ±10 test files)

---

### 3b. `lib/core/money.dart` — **LOW PRIORITY** — cek saja

**Path absolut:** `/mnt/3ca89aca-c38d-4d08-ab39-5c28b2422851/KiroProject/MONMan/lib/core/money.dart`

Kelas `MoneyFormat` menggunakan `kDefaultCurrency` sebagai nilai awal. Setelah 3a diubah, `MoneyFormat._currency` akan default ke IDR. Tidak perlu perubahan di file ini.

---

### 3c. `lib/core/countries.dart` — **MEDIUM PRIORITY** — tidak perlu diubah

**Path absolut:** `/mnt/3ca89aca-c38d-4d08-ab39-5c28b2422851/KiroProject/MONMan/lib/core/countries.dart`

Indonesia sudah ada di daftar: `Country('ID', 'Indonesia', 'IDR')`. Fungsi `countryForLocales` di onboarding akan otomatis mendeteksi Indonesia jika locale device adalah `id_ID`. Tidak perlu perubahan.

---

### 3d. Format angka IDR — **HIGH PRIORITY** — cek `lib/core/money.dart`

Karena IDR tidak memakai desimal (Rp 50.000, bukan Rp 50.000,00), setting `decimalDigits: 0` di 3a sudah cukup. Perlu memverifikasi bahwa pemisah ribuan menggunakan titik (`.`) untuk format Indonesia: `Rp 1.500.000`. Ini bergantung pada `intl` package dan `NumberFormat` yang digunakan — perlu verifikasi di `money.dart`.

---

## Area 4: Template Kategori Bawaan Indonesia

### 4a. `lib/data/built_in_category_templates.dart` — **MEDIUM PRIORITY** — EDIT EXISTING + CREATE

**Path absolut:** `/mnt/3ca89aca-c38d-4d08-ab39-5c28b2422851/KiroProject/MONMan/lib/data/built_in_category_templates.dart`

**Isi saat ini:** Satu template `_fiftyThirtyTwenty` dengan kategori universal (Rent, Groceries, Transport, Health, dll).

**Yang perlu ditambahkan:** Template baru khusus Indonesia dengan kategori lokal. Tambahkan sebagai entri kedua di `kBuiltInCategoryTemplates`.

**Kategori yang belum ada (semua Indonesia-spesifik):**
- Income: Gaji, Bonus, THR, Usaha, Investasi, Zakat Fitrah masuk (di komunitas)
- Expense > Kebutuhan Pokok:
  - `Makan` (dengan sub: Warteg/Warung, GoFood/Ojol, Masak sendiri)
  - `Kos/Kontrakan` (bukan "Rent")
  - `Transportasi` (sub: Ojol, KRL/MRT/Trans, BBM, Parkir)
  - `BPJS Kesehatan`
  - `BPJS Ketenagakerjaan`
  - `Tagihan` (sub: Listrik PLN, PDAM/Air, Gas LPG, Internet)
  - `Belanja Dapur`
- Expense > Sosial & Ibadah:
  - `Zakat/Infaq/Sedekah`
  - `Iuran RT/RW`
  - `Arisan`
  - `Kondangan/Sumbangan`
- Expense > Cicilan:
  - `KPR`
  - `Kredit Motor/Mobil (KTA)`

**Catatan implementasi:** Icon key yang digunakan harus dari set ikon yang sudah ada di aplikasi. Lihat `iconKey` yang ada di template `_fiftyThirtyTwenty` sebagai referensi.

---

### 4b. `lib/data/category_template_file.dart` — **TIDAK PERLU DIUBAH**

**Path absolut:** `/mnt/3ca89aca-c38d-4d08-ab39-5c28b2422851/KiroProject/MONMan/lib/data/category_template_file.dart`

Data model sudah cukup untuk mendukung template baru. Tidak perlu perubahan.

---

## Area 5: Parser Notifikasi/SMS Transaksi

### Status: **SUDAH ADA** infrastruktur dasar, perlu diperluas untuk Indonesia

### 5a. `lib/features/message_capture/parser/message_parser.dart` — **HIGH PRIORITY** — EDIT EXISTING

**Path absolut:** `/mnt/3ca89aca-c38d-4d08-ab39-5c28b2422851/KiroProject/MONMan/lib/features/message_capture/parser/message_parser.dart`

**Isi saat ini:** Parser sudah ada dengan pola untuk bank India. Spesifik:
- `_amount` regex: `(?:rs\.?|inr|₹)\s*([0-9]...)` → hanya mengenali `Rs.`, `INR`, `₹`
- `_debit`/`_credit` regex: hanya bahasa Inggris (`debited`, `credited`, dll)
- `_availableBalance` regex: hanya `rs.`, `inr`, `₹`
- Tidak ada pola untuk `Rp`, `IDR`, bank Indonesia, atau e-wallet Indonesia

**Perubahan yang diperlukan:**
```dart
// Tambahkan Rp dan IDR ke pola amount
static final _amount = RegExp(
  r'(?:rs\.?|inr|₹|rp\.?|idr)\s*([0-9][0-9.,]*)',
  caseSensitive: false,
);

// Tambahkan pola debit/kredit versi Indonesia
static final _debit = RegExp(
  r'\b(debited|debit|spent|withdrawn|...|'
  r'didebet|terdebet|pembayaran|pembelian|penarikan|transfer keluar)\b',
  caseSensitive: false,
);

static final _credit = RegExp(
  r'\b(credited|credit|received|...|'
  r'dikreditkan|diterima|masuk|top.?up|transfer masuk)\b',
  caseSensitive: false,
);
```

**Pola bank Indonesia yang perlu ditambahkan:**
- **BCA:** `Rp X,XX Telah TERDEBET dari rek...`, `Trx berhasil di...`
- **BRI:** `Debet Rp X dari rek BRI...`
- **BNI:** `Transaksi BNI Rp...`
- **Mandiri:** `Debet IDR X dari rek...`
- **GoPay/OVO/DANA/ShopeePay:** `Pembayaran Rp X berhasil`, `Saldo GoPay berkurang Rp X`

---

### 5b. `lib/features/message_capture/parser/bank_message.dart` — **MEDIUM PRIORITY** — EDIT EXISTING

**Path absolut:** `/mnt/3ca89aca-c38d-4d08-ab39-5c28b2422851/KiroProject/MONMan/lib/features/message_capture/parser/bank_message.dart`

Tambahkan konstanta nama sender untuk bank/e-wallet Indonesia ke `RawMessage` atau ke file terpisah `known_senders_id.dart`:
```dart
const kIndonesianBankSenders = [
  'BCA', 'BCAMOBILE', 'BRI', 'BNI', 'MANDIRI', 'CIMB',
  'GOPAY', 'OVO', 'DANA', 'SHOPEEPAY', 'LINKAJA',
  'PERMATA', 'DANAMON', 'MAYBANK', 'BTN', 'BSI',
];
```

---

### 5c. `android/app/src/sms/AndroidManifest.xml` — **TIDAK PERLU DIUBAH** (hanya update komentar)

**Path absolut:** `/mnt/3ca89aca-c38d-4d08-ab39-5c28b2422851/KiroProject/MONMan/android/app/src/sms/AndroidManifest.xml`

Permission `READ_SMS` sudah ada. Komentar masih menyebut `XPENC_SMS=on` — perlu diupdate ke `MONMAN_SMS=on` setelah `build.gradle.kts` diubah.

---

### 5d. `android/app/src/main/AndroidManifest.xml` — **LOW PRIORITY** — EDIT EXISTING (komentar saja)

**Path absolut:** `/mnt/3ca89aca-c38d-4d08-ab39-5c28b2422851/KiroProject/MONMan/android/app/src/main/AndroidManifest.xml`

Komentar-komentar di file ini menyebut `XPENC` berkali-kali (untuk BACKUP XPENC folder, dll) — ini hanya komentar, bukan fungsionalitas. Update komentar ke `MONMan` untuk konsistensi. Query package `com.yash.xpenc.conectr` perlu diputuskan: jika MONMan tidak akan berinteroperasi dengan aplikasi Connector, bisa dihapus.

---

## Ringkasan Prioritas

### HIGH PRIORITY (blokir identitas atau fungsionalitas utama)

| File | Perubahan |
|------|-----------|
| `lib/core/branding/app_info.dart` | Ganti `name`, `tagline`; pertahankan atribusi |
| `android/app/src/main/res/values/strings.xml` | `app_name` → MONMan |
| `ios/Runner/Info.plist` | `CFBundleDisplayName` → MONMan |
| `lib/core/currency.dart` | `kDefaultCurrency` → IDR, `decimalDigits: 0` |
| `lib/core/world_tax.dart` | Hapus US/UK/Germany calculators |
| `lib/features/calculators/world_tax_bodies.dart` | Hapus non-Indonesia tax bodies |
| `lib/features/calculators/tax_calculator_screen.dart` | Ganti ke layar PPh 21 Indonesia |
| `lib/features/calculators/calculator_kind.dart` | `indiaToolsFor` → `indonesiaToolsFor` |

### MEDIUM PRIORITY (penting untuk kegunaan lokal)

| File | Perubahan |
|------|-----------|
| `pubspec.yaml` | Ganti `name: xpenc` → `name: monman` (+ update semua imports) |
| `android/app/build.gradle.kts` | `applicationId`, `namespace` → MONMan |
| `lib/features/about/about_screen.dart` | Dua string hardcoded `Share XPENC` |
| `lib/features/onboarding/onboarding_screen.dart` | Beberapa string hardcoded XPENC |
| `lib/core/calculators.dart` | Adapt `IncomeTaxCalculator` → PPh 21, `GstCalculator` → PPN |
| `lib/features/calculators/calculator_screen.dart` | GST rates → PPN, hapus PPF atau adapt |
| `lib/data/built_in_category_templates.dart` | Tambah template Indonesia baru |
| `lib/features/message_capture/parser/message_parser.dart` | Tambah pola bank Indonesia |
| `lib/features/message_capture/parser/bank_message.dart` | Tambah daftar sender bank Indonesia |

### LOW PRIORITY (nice-to-have)

| File | Perubahan |
|------|-----------|
| `assets/l10n/de.json`, `hi.json`, `ja.json`, `ru.json` | Ganti string XPENC di terjemahan |
| `web/manifest.json` | Ganti nama PWA |
| `lib/core/branding/brand_mark.dart` | Desain ulang logo X → M |
| `android/app/src/main/AndroidManifest.xml` | Update komentar XPENC → MONMan |
| `test/*.dart` (±60 file) | Rename `package:xpenc/` → `package:monman/` |

---

## File Yang TIDAK Perlu Disentuh

- `LICENSE` — WAJIB dipertahankan apa adanya
- `lib/core/countries.dart` — Indonesia sudah ada di daftar dengan IDR
- `lib/core/loan_amortization.dart` — matematika anuitas sudah benar untuk KPR/KTA Indonesia
- `lib/data/category_template_file.dart` — data model sudah cukup
- `android/app/src/sms/AndroidManifest.xml` — READ_SMS sudah ada
- `lib/features/message_capture/capture_service.dart` — arsitektur sudah baik
- `lib/features/message_capture/ocr_service.dart` — OCR Tesseract offline sudah berjalan

---

## Catatan Teknis Tambahan

### Tentang Package Name
Mengubah `name: xpenc` di `pubspec.yaml` ke `name: monman` memerlukan:
1. Update semua `import 'package:xpenc/...'` di ±60 file test
2. Update `tool/store_shots/store_shots_test.dart`
Ini bisa dilakukan dengan find-replace global. Lakukan sebagai commit terpisah setelah semua perubahan fungsional selesai.

### Tentang Flat Rate untuk Pinjaman
`LoanCalculatorScreen` saat ini hanya menghitung **bunga efektif/anuitas**. Untuk kredit kendaraan/KTA Indonesia yang menggunakan **bunga flat**, perlu menambahkan toggle "Flat / Efektif" dan formula:
- Bunga flat: `bunga_per_bulan = (pokok × rate × tahun) / (12 × tahun)`, EMI = `(pokok + total_bunga) / total_bulan`
Ini memerlukan tambahan parameter di `LoanAmortization` atau class baru `FlatRateLoan`.

### Tentang Pajak Bunga FD (20%)
`DepositCalculator.fixedDeposit()` menghitung maturity bruto. Untuk menampilkan opsi pajak bunga final 20%, perlu parameter tambahan `taxWithholding: bool` yang mengurangi hasil bunga 20%.

### Tentang Parser SMS Indonesia
Parser sudah ada dengan arsitektur yang baik (confidence scoring, reject reasons). Pola yang ada sudah cukup sebagai dasar — hanya perlu menambahkan regex untuk Rp/IDR dan terminologi bank Indonesia. Tidak perlu menulis ulang dari scratch.
