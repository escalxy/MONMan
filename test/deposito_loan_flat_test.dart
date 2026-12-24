import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monman/core/calculators.dart';
import 'package:monman/core/l10n/l10n.dart';
import 'package:monman/core/loan_amortization.dart';
import 'package:monman/core/money.dart';
import 'package:monman/features/calculators/loan_calculator_screen.dart';

Money r(num rupees) => Money.fromRupees(rupees);

void main() {
  group('Deposito pajak bunga final 20%', () {
    test('FD: pajak = 20% bunga, bersih = kotor - pajak', () {
      final res = DepositCalculator.fixedDeposit(
        principal: r(100000),
        annualRatePct: 7,
        months: 60,
      );
      expect(res.returns, const Money(4147782));
      expect(res.tax, Money.fromPaise((4147782 * 0.2).round()));
      expect(res.netInterest, res.returns - res.tax);
      expect(res.netMaturity, res.invested + res.netInterest);
    });

    test('FD: taxWithholding false tidak memotong pajak', () {
      final res = DepositCalculator.fixedDeposit(
        principal: r(100000),
        annualRatePct: 7,
        months: 60,
        taxWithholding: false,
      );
      expect(res.tax, const Money.zero());
      expect(res.netInterest, res.returns);
      expect(res.netMaturity, res.maturity);
    });

    test('RD: pajak 20% dari bunga', () {
      final res = DepositCalculator.recurringDeposit(
        installment: r(5000),
        annualRatePct: 7,
        months: 12,
      );
      expect(res.tax, Money.fromPaise((res.returns.paise * 0.2).round()));
      expect(
        DepositCalculator.recurringDeposit(
          installment: r(5000),
          annualRatePct: 7,
          months: 12,
          taxWithholding: false,
        ).tax,
        const Money.zero(),
      );
    });
  });

  group('Pinjaman bunga flat', () {
    test('Rp 12.000.000, 12% p.a., 12 bulan', () {
      final principal = r(12000000);
      final rows = LoanAmortization.flatSchedule(
        principal: principal,
        annualRatePct: 12,
        tenureMonths: 12,
      );
      expect(rows, hasLength(12));
      for (final row in rows) {
        expect(row.interest, r(120000));
        expect(row.principal, r(1000000));
        expect(row.principal + row.interest, r(1120000));
      }
      final totalInterest = rows.fold(
        const Money.zero(),
        (Money s, row) => s + row.interest,
      );
      final totalPrincipal = rows.fold(
        const Money.zero(),
        (Money s, row) => s + row.principal,
      );
      expect(totalInterest, r(1440000));
      expect(principal + totalInterest, r(13440000));
      expect(totalPrincipal, principal);
      expect(rows.last.balance, const Money.zero());
    });

    test('sisa pembulatan pokok ditanggung cicilan terakhir', () {
      final principal = Money.fromPaise(1000001);
      final rows = LoanAmortization.flatSchedule(
        principal: principal,
        annualRatePct: 10,
        tenureMonths: 3,
      );
      expect(
        rows.fold(const Money.zero(), (Money s, row) => s + row.principal),
        principal,
      );
      expect(rows.last.balance, const Money.zero());
    });

    test('tenor nol menghasilkan jadwal kosong', () {
      expect(
        LoanAmortization.flatSchedule(
          principal: r(1000),
          annualRatePct: 10,
          tenureMonths: 0,
        ),
        isEmpty,
      );
    });

    test('efektif tidak berubah: EMI Rp 100.000 10% 12 bulan', () {
      final emi = LoanAmortization.calculateEmi(
        principal: r(100000),
        annualRatePct: 10,
        tenureMonths: 12,
      );
      expect(emi.rupees, closeTo(8791.59, 1));
    });
  });

  group('layar pinjaman', () {
    // No language pack is loaded: tr() hands the Indonesian keys back as
    // they are, so 'Bunga flat' is found by its own text.
    setUp(() => L10n.debugUse('en', const {}));

    testWidgets('toggle Bunga flat mengubah cicilan di layar pinjaman', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: LoanCalculatorScreen()),
        ),
      );
      await tester.pump();

      // Default form: Rp1.000.000, 9% p.a., 5 tahun (60 bulan). Flat:
      // bunga Rp7.500/bulan, pokok 1.666.666 paise/bulan, cicilan
      // 2.416.666 paise (tampil Rp24.167), total 1.000.000 + 60 × 7.500.
      expect(find.text('Bunga flat'), findsOneWidget);
      expect(find.text('Prepay every month'), findsOneWidget);
      expect(find.text('Rp24.167'), findsNothing);
      expect(find.text('Total payable Rp1.450.000'), findsNothing);

      await tester.tap(find.text('Bunga flat'));
      await tester.pump();

      expect(find.text('Rp24.167'), findsOneWidget);
      expect(find.text('Total payable Rp1.450.000'), findsOneWidget);
      expect(find.text('Prepay every month'), findsNothing);
    });
  });
}
