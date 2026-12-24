# Indonesian bank and e-wallet message parsing in MessageParser

The commit adds Rp/IDR amount parsing, Indonesian debit and credit keywords, and Indonesian bank and e-wallet sender templates. `ParsedMessage` gains a `currency` field (default `'IDR'`). A new test group covers the examples from the request. The changes stay inside the parser and sender-template files, and the existing tests were not modified. The coder's record says plainly that no tests were run, so nothing is claimed as passed.

Watch for: (1) "first verb wins" can call an incoming merchant payment ("Pembayaran QRIS diterima Rp…") a debit (possible). (2) Existing installs only get the new sender rules if a schema upgrade runs `_seedSenderRules` (likely, outside this diff). (3) Nothing was executed, so analyze and test results are unknown.

**Verdict**: APPROVED

## High-level view

Amounts now go through one regex that accepts `Rp`, `Rp.`, `IDR` and the legacy `Rs`/`INR`/`₹`. A shape-based `_parseNumber` decides whether `.` and `,` are thousands or decimals. It resolves `50.000`, `150.000,00`, `1,500,000.00` and `250000` correctly, and the old Indian test inputs still read the same.

Direction keeps the old English regexes and adds Indonesian phrases. The earliest match wins. A bare `masuk` is only a fallback, and `kartu kredit` / `kartu debit` are blanked before matching. Declined, OTP and promo vocabulary was extended so the new keywords do not book fake expenses.

Short Indonesian sender codes match only as a whole word of the sender ID, so `BRI` does not claim `LIBRIS`. Indonesian templates sit first in the list. The sender list lives in `bank_templates.dart`, not `bank_message.dart`, so touching that file is justified.

<details>
<summary>Issues (4)</summary>

1. **Incoming "Pembayaran … diterima" read as debit (possible)** — `pembayaran` sits at the start of the text and beats a later `diterima`, so a merchant's QRIS receipt becomes an expense. Consider a follow-up that treats `diterima` after `pembayaran` as a credit, or add a test that pins the current behaviour.
2. **Seeding for existing installs (likely)** — `kSeedSenderRules` now includes the Indonesian rows, but `_seedSenderRules` runs only on create and on specific `from <` upgrades (`database.dart` 298, 309, 969). Existing installs will not receive them without a schema bump. Confirm that is acceptable for MONMan, or add a migration step separately.
3. **User-typed hyphenated sender patterns (possible)** — `normalizeSenderPattern('BRI-INFO')` yields `BRIINFO`, which `tracksSender` does not match against `BRI-INFO`. The seeded `BRI` rule covers the common case. This behaviour was already there, and a follow-up could handle it.
4. **Tooling not run (non-blocking)** — `flutter analyze` and `flutter test` were not executed, and the coder said so. Run `flutter test test/message_parser_test.dart test/bank_sms_templates_test.dart` before relying on this. `test/calculators_test.dart` was already broken and was correctly left alone.

</details>

<details>
<summary>Details</summary>

### Amount parsing and the thousands/decimal ambiguity

I traced the amount regex and `_parseNumber` against the request's examples and the existing tests. `Rp 1.500.000,00` has both separators and a 2-digit tail after the last one, so it is decimal and gives 1500000. `Rp50.000` has a single separator with a 3-digit tail, so it is thousands and gives 50000. `IDR 250000` has no separator. `IDR 1,500,000.00` gives 1500000. `Rp 1.500` gives 1500, and `Rp 1.50` gives 1.50, which is a sane reading. A trailing sentence period or `,-` is not swallowed because the number pattern needs a digit after each separator. The `(?<![a-z])` lookbehind keeps `corp 100` from reading as `Rp`. The legacy inputs `Rs.500.00`, `Rs 2,000.00`, `Rs.12,345.67`, `INR 1,00,000`, `Rs.0.01` and `Rs.19.99` still parse to the same values.

Behaviour change, disclosed by the coder: a legacy `Rs.1.234` used to read as 1.23 and now reads as 1234. That fits the Indonesian convention. No existing test covers it.

Regex escaping: `_amount` and `_availableBalance` concatenate raw strings with `_num`, and capture groups are numbered consistently (1/2/3 for the amount, 1 for the balance). The merchant pattern is a non-raw string with `\\b` and the interpolated `$_idName`, which is correct. Null-safety holds, because `found!` is only reached after `amount != null`.

### Direction keywords and false positives

All the request's examples trace correctly. BCA `Transfer masuk` gives a credit, with merchant `BUDI SANTOSO` and hint `7890`. `Pembayaran Rp50.000 di INDOMARET` gives a debit of 50000, with merchant `INDOMARET` and balance 1234567. DANA `Top up` gives a debit. `Cashback Rp5.000 dari GoPay` gives a credit of 5000. Livin `Tarik tunai IDR 250000` gives a debit. BRImo `Transfer keluar Rp 2.000.000,00` gives a debit of 2000000. `IDR 1,500,000.00 diterima` gives a credit of 1500000. The OTP, promo, balance-only and `gagal` cases are rejected with the expected reasons.

Whole-word boundaries stop `pembayaran` from matching `bayar`, and `dibayar` and `dimasukkan` match nothing. `kartu kredit` is blanked before the direction match, so a card payment stays a debit and a card promo is rejected. The weak `masuk` only decides when nothing else matched. `Top up …, saldo masuk` stays a debit.

The one residual risk is the "earliest verb wins" rule. A merchant-side notice such as "Pembayaran QRIS diterima Rp…" has `pembayaran` first and reads as a debit. This is a limit of the existing design, not a new bug in the diff, and it is not covered by a test.

### Regression check against existing tests

I walked `message_parser_test.dart` and `bank_sms_templates_test.dart` (HDFC, Federal Bank, IPPB, noise, direction, account hint, confidence). None of the new Indonesian patterns match their inputs. New merchant patterns sit after the English ones, so existing merchant results do not change. The Federal Bank mandate message still has no direction and is still rejected. The balance regex's added `saldo` and `rp|idr` alternatives are inside the same group, so `Bal Rs 669.95` and `BAL-Rs.1050.95` still match. The `ParsedMessage.currency` default keeps the existing constructors in `screenshot_parser.dart` and `ai_removal_migration_test.dart` compiling.

### Sender matching

The `exactShortCodes` flag limits codes under 6 characters to whole-word matches, so `BRI-INFO`, `BNI-SMS`, `BRImo` and `BCA` match. `LIBRIS`, `BNIAGA`, `BLUE` and `OVOMART` do not. Longer codes (`BCAKARTU`, `CIMBNIAGA`, `DANAMON`) still match as substrings. The Indonesian templates come first, so they win over the legacy Indian ones. `looksLikeBankSender` also accepts any known template, so `BCA` (3 letters) now passes. The sender codes were not checked against real samples, and the file header says never to guess codes. The coder flagged this and asked for confirmation.

### Scope and honesty

The commit touches `bank_message.dart`, `bank_templates.dart`, `message_parser.dart`, `test/message_parser_test.dart` and the verification note. It does not touch Kotlin or Android files, `build-apk.yml`, the SMS flag, `test/calculators_test.dart`, UI files or `pubspec.yaml`. The test-file diff has no removed lines, so no existing assertion was weakened. The verification note states that Flutter was absent, that nothing was run, and that no result is claimed. I did not run any build or test.

</details>

<details>
<summary>File map</summary>

- `lib/features/message_capture/parser/message_parser.dart`: Rp/IDR amount parsing, Indonesian keywords, noise vocabulary, merchant and account hints, `currency`.
- `lib/features/message_capture/parser/bank_message.dart`: `ParsedMessage.currency`.
- `lib/features/message_capture/parser/bank_templates.dart`: Indonesian templates, `exactShortCodes`, whole-word matching.
- `test/message_parser_test.dart`: new Indonesian test group appended.
- `.agents/tasks/monman-parser-verification.md`: coder's evidence.

Full diff: `git show HEAD`.

</details>
