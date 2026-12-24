import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monman/features/calculators/calculator_kind.dart';
import 'package:monman/features/calculators/calculator_screen.dart';
import 'package:monman/features/calculators/world_tax_bodies.dart';

void main() {
  for (final kind in CalculatorKind.values) {
    testWidgets('${kind.label} calculator renders and recomputes', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(home: CalculatorScreen(kind: kind)));
      expect(tester.takeException(), isNull);
      expect(find.text('BETA'), findsOneWidget);

      // Clearing the first field must not throw (blank input reads as 0).
      await tester.enterText(find.byType(TextField).first, '');
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Income Tax renders Indonesian PPh 21', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(home: CalculatorScreen(kind: CalculatorKind.incomeTax)),
    );

    expect(TaxCountry.values, [TaxCountry.indonesia]);
    expect(find.text('PPh 21'), findsWidgets);
    expect(find.text('Status PTKP'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, '10000000');
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
