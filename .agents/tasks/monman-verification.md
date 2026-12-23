# MONMan verification: pajak bunga final & bunga flat

## Files changed
- lib/core/calculators.dart (GrowthResult.tax/netInterest/netMaturity, kFinalInterestTaxRate, taxWithholding on fixedDeposit & recurringDeposit)
- lib/core/loan_amortization.dart (new LoanAmortization.flatSchedule; existing methods untouched)
- lib/features/calculators/calculator_screen.dart (FD/RD tax toggle + breakdown)
- lib/features/calculators/loan_calculator_screen.dart (Jenis bunga toggle)
- test/deposito_loan_flat_test.dart (new)

## Formulas
- Tax = round(bunga kotor x 0.20) if taxWithholding (default true) and bunga > 0, else 0. Bunga bersih = kotor - pajak. `maturity`/`returns` stay gross (backward compatible); `netMaturity` = maturity - tax.
- Flat: bunga/bulan = round(pokok x rate% / 1200); pokok/bulan = pokok ~/ tenor, cicilan terakhir menanggung sisa; cicilan = pokok/bulan + bunga/bulan; total bunga = bunga/bulan x tenor.

## Commands run
- `flutter` is NOT installed on this machine (`bash: flutter: command not found`; no SDK found). `flutter pub get`, `flutter analyze` and `flutter test` could NOT be run. Nothing is verified by tooling; code was only reviewed by reading.

## Pre-existing issues seen by reading
- test/calculators_test.dart references IncomeTaxCalculator/TaxInput/TaxRegime/TaxBreakdown, which no longer exist in lib/core/calculators.dart, so that file already fails to compile. Not touched. Its FD/RD assertions use gross `maturity`/`returns`, which are unchanged, so no test was edited.

## Decisions
- taxWithholding default true only adds `tax`; existing callers reading maturity/returns see identical numbers.
- Flat mode hides the prepayment section (flat interest does not fall on early payment); efektif unchanged.
- Tax toggle uses CalcModeToggle (existing widget). Tax breakdown card shown when tax on and tenure > 0.

## STATUS: analyze and tests were NOT run (no Flutter SDK on this machine)
Commands the user must run:
`flutter pub get && flutter analyze && flutter test test/deposito_loan_flat_test.dart test/loan_amortization_test.dart test/calculations_screen_test.dart`
then the full `flutter test`.
test/calculators_test.dart already failed to compile before this change (references removed IncomeTaxCalculator); intentionally not fixed.

## Static self-review (by reading)
- Types/imports: only existing imports used; `schedule ?? LoanAmortization.schedule(...)` both yield the same record list type; `schedule!` is guarded by `_flat`; new params are optional with defaults, so existing callers (providers.dart loan code, tests) compile unchanged.
- No switch statements added or changed.
- Hand-computed test values:
  - FD 100.000 @7% 60 mo: gross interest 4.147.782 paise-units (existing test value); tax = round(4147782 x 0.2) = 829.556; net = 3.318.226.
  - Flat 12.000.000 @12% x12: bunga = 1.200.000.000 x 12/1200 = 12.000.000 paise = Rp 120.000; pokok = Rp 1.000.000; cicilan Rp 1.120.000; total bunga Rp 1.440.000; total bayar Rp 13.440.000; saldo akhir 0.
  - Rounding case 1.000.001 paise / 3 bulan: 333.333 + 333.333 + 333.335 = 1.000.001, saldo akhir 0.
- Risk: the widget test (l10n `tr` under ProviderScope + MaterialApp) is unrun and may need adjusting.
