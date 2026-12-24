# Review: test/calculators_test.dart rewritten for PPh 21 and PPN

Test file rewritten to drop the removed India income-tax API and cover the Indonesian PPh 21 calculator, PPN, and the 20% final deposit tax. All symbols resolve against lib/, and every expected number re-derives correctly. Tests were not executed; the coder's note says so.

Watch for: no TER (PMK 168/2023) in lib/, so none is tested (confirmed, informational, not blocking). Tests are unrun because Flutter is absent (confirmed).

**Verdict**: APPROVED

## High-level view

Old `IncomeTaxCalculator` tests are replaced by PPh 21 tests that pin PTKP values, the biaya jabatan cap, every bracket boundary, and monthly figures. The old GST tests became PPN tests that cover add and extract at 11%, 12%, 18% and 0%, plus rounding. FD and RD tests are kept and a new test covers the 20% final tax. Only the test file and a note changed in the commit.

<details>
<summary>Issues (2)</summary>

1. **No TER coverage** — `lib/core/calculators.dart` has no TER implementation, so none is tested. Add TER code and tests later if the feature is wanted (informational).
2. **Tests not run** — the verification note states `flutter analyze/test` were not executed. Run `flutter pub get && flutter analyze test/calculators_test.dart && flutter test test/calculators_test.dart` before merging.

</details>

<details>
<summary>Details</summary>

## Symbol and type check against lib/

Every symbol used exists with the matching shape. `DepositCalculator.fixedDeposit` and `recurringDeposit` take the named parameters used, and `GrowthResult` exposes `tax`, `netInterest`, `netMaturity`, `returns`, `invested` and `maturity`. `GstCalculator.compute` takes `amount`, `ratePct` and `inclusive` and returns a record `(base, tax, total)`. `PtkpStatus` has `tk0..tk3` and `k0..k3` plus `ptkp` and `label`. `PphDuaSatuCalculator.compute(grossTahunan:, ptkpStatus:)` returns a `PphDuaSatuResult` with `biayaJabatan`, `penghasilanNetto`, `ptkp`, `pkp`, `pphTahunan`, `pphBulanan`, `takeHomeBulanan` and `effectiveRatePct`. `TaxSummary` and `TaxLine` (with `isTax`) exist in `world_tax.dart` and the constructor arguments match. `Money`, `Money.zero()`, `Money.fromRupees(num)`, `+`, and `*` (int) are present. The package name is `xpenc`, so the imports resolve. No references remain to `IncomeTaxCalculator`, `TaxInput`, `TaxRegime` or `TaxBreakdown` in lib/ or test/. Const use is valid (`const Money(...)`, `const Money.zero()`).

## Re-derived expectations

PPh 21 matches the lib constants and the official rules. PTKP is 54 jt for TK/0, plus 4,5 jt per dependent and plus 4,5 jt for married. Brackets are 5% to 60 jt, 15% to 250 jt, 25% to 500 jt, 30% to 5 M and 35% above. Biaya jabatan is 5% capped at 6 jt. Checked values: 120 jt gross gives PKP 60 jt and tax 3.000.000; 310 jt gives 31.500.000; 360 jt gives 44.000.000; 560 jt gives 94.000.000; 5,06 M gives 1.444.000.000. The +Rp 1 and +Rp 100 boundary cases (3.000.015, 31.500.025, 94.000.030, 1.444.000.035) are correct, as are the PTKP variants, monthly figures (250.000, 2.625.000) and effective rates. PPN rounding cases (110,11 to 110; 5,5 to 6; 1111×100/111 to 1001) agree with Dart's half-away-from-zero `round()`. The deposit tax checks out: 4.147.782 × 20% = 829.556,4 rounds to 829.556. No lib/ vs official discrepancy found, apart from the missing TER and the fact that biaya jabatan ignores pension/JHT contributions, which lib/ does not model (possible, informational).

## Retained and dropped tests

All non-India tests from the previous version are kept: FD, RD, zero tenure, SIP, SIP step-up, lumpsum and PPF. The two old GST tests (18% add and extract) live on in the 18% test. Only the `IncomeTaxCalculator` group was removed, as requested. No assertion was weakened. `maturity` stays gross, so the old FD and RD expected values are unchanged.

## Scope and verification note

`git diff 51d4c71 HEAD --stat` shows only `test/calculators_test.dart` and `.agents/tasks/monman-calc-test-verification.md`. Nothing under lib/, other tests, android/, .github/ or assets changed. The verification note says outright that analyze and test were not run and that the checks were static review plus hand calculation.

</details>
