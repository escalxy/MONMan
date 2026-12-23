import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xpenc/core/calculators.dart';
import 'package:xpenc/core/loan_amortization.dart';
import 'package:xpenc/core/money.dart';
import 'package:xpenc/features/calculators/loan_calculator_screen.dart';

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
    expect(find.text('Bunga flat'), findsOneWidget);
    final before = tester.widgetList<Text>(find.byType(Text)).map((t) => t.data);
    await tester.tap(find.text('Bunga flat'));
    await tester.pump();
    final after = tester.widgetList<Text>(find.byType(Text)).map((t) => t.data);
    expect(after.toList(), isNot(before.toList()));
    expect(find.text('Prepay every month'), findsNothing);
  });
}
