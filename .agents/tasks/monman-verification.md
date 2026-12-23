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
