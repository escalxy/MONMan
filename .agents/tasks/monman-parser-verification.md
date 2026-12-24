# MONMan parser: verification record

## What was and was NOT run

- Flutter and Dart are not installed on this machine (`which flutter dart` found neither).
- NOT run: `flutter pub get`, `flutter analyze`, `flutter test`. No test result is claimed.
- Done instead: a static review (types, null-safety, imports, regex escaping) and a hand trace of every new regex against every new test example.

Run these yourself:

```
flutter pub get && flutter analyze && flutter test test/message_parser_test.dart test/bank_sms_templates_test.dart
flutter test
```

`test/calculators_test.dart` is already broken (it references the removed `IncomeTaxCalculator`) and was left alone. It will fail the full run for that reason.

## Files

Changed:

- `lib/features/message_capture/parser/message_parser.dart`
- `lib/features/message_capture/parser/bank_message.dart`: `ParsedMessage` gets `currency` (named, default `'IDR'`). Existing constructors, including `screenshot_parser.dart` and `ai_removal_migration_test.dart`, still compile.
- `lib/features/message_capture/parser/bank_templates.dart`: **extra file**. The sender list does not live in `bank_message.dart`. It lives here (`kBankSmsTemplates`, `templateForSender`, `tracksSender`), so the senders had to be added here.
- `test/message_parser_test.dart`: new group appended; no existing assertion was touched.

## Amount decisions

- Pattern: `(?<![a-z])(rp.?|idr)` or `(rs.?|inr|₹)`, optional whitespace, then `[0-9]+(?:[.,][0-9]+)*`. The lookbehind stops `corp 100` from reading as `Rp`. A trailing sentence period is not swallowed.
- `_parseNumber` decides by shape:
  - both `.` and `,` present: the last one is the decimal mark if followed by 1-2 digits (`1.500.000,00`, `1,500,000.00`);
  - repeated separators: thousands (`1.250.000`, `1,00,000`);
  - a single separator followed by exactly 3 digits is thousands (`50.000`), unless the integer part is `0`;
  - a single separator followed by any other length is decimals (`500.00`, `12,5`).
- Conversion goes through the existing `Money.tryParse`, so integer minor units are unchanged. `Money.fromRupees(1500000)` is the expected value in tests.
- Behaviour change: a legacy `Rs.1.234` used to read as 1.23 and now reads as 1234. This is the Indonesian convention. `Rs.1234.56`, `Rs.0.01` and `INR 1,00,000` are unchanged.
- Currency: `IDR` for Rp/IDR, `INR` for Rs/INR/₹.
- The balance regex also accepts `saldo` and Rp/IDR, so `Saldo Rp 1.234.567` is never taken as the amount.

## Direction decisions

- Old English regexes are kept. Indonesian phrases are added as `_idDebit` and `_idCredit`.
- The earliest verb wins, as before.
- Bare `masuk` is weak. It decides only when no other keyword matched, so `Top up ..., saldo masuk` is a debit.
- `transfer masuk`, `transfer keluar` and `transfer ke` are phrases. A bare `transfer` is not a keyword.
- `kartu kredit` and `kartu debit` are blanked before matching, so card-product wording does not set a direction.
- Whole-word boundaries are used throughout, so `pembayaran` does not hit `bayar`, and `dibayar` and `dimasukkan` do not match.
- No keyword: unchanged (`noDirection`, `balanceOnly` or `promotional`).
- Added filtering (not in the request, to avoid booking fake expenses): declined `gagal`, `ditolak`, `tidak berhasil`; OTP `kode verifikasi`, `jangan bagikan/beritahukan/berikan`, `rahasiakan`; promo `promo`, `diskon`, `penawaran`, `ajukan sekarang`.
- Account hint now also reads `rek`/`rekening` followed by digits (last 4 digits).
- Merchant extraction gained `di X`, `kepada X`, `dari X` and `ke X`. `ke rek ...` is excluded, and the name stops at words like `pada`, `berhasil`, `ref`, `saldo`. The patterns sit after the English ones, so English results are unchanged.

## Sender decisions

- Each Indonesian bank and e-wallet is a new `BankSmsTemplate`, placed first so it wins ties.
- New `exactShortCodes` flag: codes under 6 characters (`BCA`, `BRI`, `BNI`, `BSI`, `BTN`, `BLU`, `KROM`, `JAGO`, `DANA`, `OVO`, `BRIMO`, `LIVIN`, `GOPAY`, `CIMB`) must equal a whole word of the sender ID, split on non-alphanumerics. `BRI-INFO` and `BNI-SMS` match. `LIBRIS`, `BNIAGA` and `OVOMART` do not.
- Longer codes keep substring matching. `BCAKARTU` covers `BCAKartuKredit`, `CIMBNIAGA` covers CIMB Niaga, and `MANDIRI` covers Bank Mandiri.
- Existing Indian templates keep substring matching; none were removed.
- `looksLikeBankSender` also returns true for any known template sender, so `BCA` (3 letters) and `BCAKartuKredit` (more than 12 letters) count as banks.

## Assumptions and leftovers

- Sender codes were NOT checked against real samples. The existing file says never to guess codes, so these follow your list and the forms you named. Please confirm them against real messages.
- `kSeedSenderRules` now seeds the Indonesian rows too, because it is derived from the templates. Whether `_seedSenderRules` runs for existing installs is untouched.
- India leftovers kept as asked: HDFC, Federal, IPPB, Yes, ICICI, SBI, Axis, Kotak and PNB templates; the `Rs`/`INR`/`₹` patterns; UPI reference and VPA handling; the sender regex `^[A-Z]{2}-...`.
- `bank_templates.dart` doc comments and `kBankSupportIssueUrl` still point to XPENC; not changed.
- The XPENC_SMS flag, Kotlin code and `build-apk.yml` were not touched.
