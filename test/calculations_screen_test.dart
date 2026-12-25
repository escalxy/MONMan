import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monman/data/providers.dart';
import 'package:monman/features/calculators/calculations_screen.dart';
import 'package:monman/features/calculators/calculator_kind.dart';
import 'package:monman/features/calculators/world_tax_bodies.dart';

/// More → Calculations: every calculator on one page; PPN, PPF and PPh 21
/// only for someone in Rp (Indonesian Rupiah).
void main() {
  test('Rp is Indonesia; anything else is not', () {
    expect(indonesiaToolsFor('IDR'), isTrue);
    expect(indonesiaToolsFor('USD'), isFalse);
    expect(indonesiaToolsFor('EUR'), isFalse);
  });

  test('outside Rp, Indonesia-only tools drop off the calculator list', () {
    expect(CalculatorKind.shownFor(indonesia: true), CalculatorKind.values);
    expect(CalculatorKind.shownFor(indonesia: false), [
      CalculatorKind.deposit,
      CalculatorKind.loan,
      CalculatorKind.incomeTax,
      CalculatorKind.sip,
    ]);
    expect(
      CalculatorKind.incomeTax.subtitleFor(indonesia: false),
      isNot(contains('India')),
    );
  });

  test('Income Tax always targets Indonesia', () {
    // MONMan only supports Indonesia — all currencies see the same list.
    expect(TaxCountry.offeredFor('IDR'), TaxCountry.values);
    expect(TaxCountry.offeredFor('USD'), TaxCountry.values);
    expect(TaxCountry.forCurrency('IDR'), TaxCountry.indonesia);
    expect(TaxCountry.forCurrency('USD'), TaxCountry.indonesia);
    expect(TaxCountry.forCurrency('GBP'), TaxCountry.indonesia);
  });

  for (final indonesia in [true, false]) {
    testWidgets('the page lists ${indonesia ? 'every' : 'the non-Indonesian'} '
        'calculator, by section', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [indonesiaToolsProvider.overrideWithValue(indonesia)],
          child: const MaterialApp(home: CalculationsScreen()),
        ),
      );
      expect(tester.takeException(), isNull);
      for (final kind in CalculatorKind.values) {
        expect(
          find.byKey(ValueKey('calculation:${kind.name}')),
          indonesia || !kind.indonesiaOnly ? findsOneWidget : findsNothing,
          reason: kind.name,
        );
      }
      expect(find.text('SAVE & GROW'), findsOneWidget);
      expect(find.text('BORROW'), findsOneWidget);
      expect(find.text('TAX'), findsOneWidget);
      // Outside Rp the page shows where the Indonesia-only tools went.
      expect(
        find.text('Indonesia calculators'),
        indonesia ? findsNothing : findsOneWidget,
      );
    });
  }
}
