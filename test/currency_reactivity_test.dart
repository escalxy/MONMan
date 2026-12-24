import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monman/core/currency.dart';
import 'package:monman/core/money.dart';
import 'package:monman/core/widgets/money_text.dart';

/// A change of currency must reformat amounts already on screen — not just the
/// next screen the user opens. This mirrors how `app.dart` reconfigures
/// [MoneyFormat] and rebuilds the [CurrencyScope] that [MoneyText] depends on.
class _Harness extends StatefulWidget {
  const _Harness();

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  bool _usd = false;

  @override
  Widget build(BuildContext context) {
    final currency = _usd ? currencyForCode('USD') : kDefaultCurrency;
    MoneyFormat.configure(currency: currency, showSymbol: true);

    return MaterialApp(
      home: CurrencyScope(
        currency: currency,
        showSymbol: true,
        child: Scaffold(
          body: Column(
            children: [
              const MoneyText(Money(125050)),
              ElevatedButton(
                onPressed: () => setState(() => _usd = true),
                child: const Text('switch'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

void main() {
  tearDown(() => MoneyFormat.configure(
        currency: kDefaultCurrency,
        showSymbol: true,
      ));

  testWidgets('a live amount reformats when the currency changes',
      (tester) async {
    await tester.pumpWidget(const _Harness());

    // The default is the Rupiah, which shows no cents.
    expect(find.textContaining('Rp'), findsOneWidget);
    expect(find.textContaining('Rp1.25'), findsOneWidget);
    expect(find.textContaining(r'$'), findsNothing);
    expect(find.textContaining('.50'), findsNothing);

    await tester.tap(find.text('switch'));
    await tester.pump();

    expect(find.text(r'$1,250.50'), findsOneWidget);
    expect(find.textContaining('Rp'), findsNothing);
  });
}
