import 'package:flutter_test/flutter_test.dart';
import 'package:monman/core/currency.dart';
import 'package:monman/core/money.dart';

void main() {
  group('Money', () {
    test('stores paise as integers', () {
      expect(const Money(1250).rupees, 12.50);
      expect(Money.fromRupees(12.5).paise, 1250);
    });

    test('rounds to nearest paisa instead of drifting', () {
      // 0.1 + 0.2 != 0.3 in floating point. Integer paise must not care.
      final a = Money.fromRupees(0.1);
      final b = Money.fromRupees(0.2);
      expect((a + b).paise, 30);
      expect(a + b, Money.fromRupees(0.3));
    });

    test('arithmetic stays exact across many additions', () {
      var total = const Money.zero();
      for (var i = 0; i < 1000; i++) {
        total = total + Money.fromRupees(0.01);
      }
      expect(total.paise, 1000);
      expect(total.rupees, 10.0);
    });

    test('tryParse handles symbols, separators and junk', () {
      expect(Money.tryParse('1,250.50')?.paise, 125050);
      expect(Money.tryParse('₹1250')?.paise, 125000);
      expect(Money.tryParse('  99 ')?.paise, 9900);
      expect(Money.tryParse('abc'), isNull);
      expect(Money.tryParse(''), isNull);
    });

    test('tryParse reads Indonesian thousand dots', () {
      // The default currency is the Rupiah, which has no decimals.
      expect(Money.tryParse('50.000')?.paise, 5000000);
      expect(Money.tryParse('1.250')?.paise, 125000);
      expect(Money.tryParse('1.250.000')?.paise, 125000000);
      expect(Money.tryParse('Rp1.250.000')?.paise, 125000000);
      expect(Money.tryParse('Rp 1.250.000,50')?.paise, 125000050);
      expect(Money.tryParse('1.250,5')?.paise, 125050);
      expect(Money.tryParse('-1.250.000')?.paise, -125000000);
      // Everything else reads as it always has.
      expect(Money.tryParse('1250000')?.paise, 125000000);
      expect(Money.tryParse('1,250,000')?.paise, 125000000);
      expect(Money.tryParse('1,250.50')?.paise, 125050);
      expect(Money.tryParse('12.50')?.paise, 1250);
      expect(Money.tryParse('0.5')?.paise, 50);
      expect(Money.tryParse('0.500')?.paise, 50);
      // A decimal currency keeps a lone dot as its decimal mark.
      final usd = currencyForCode('USD');
      expect(Money.tryParse('1.250', currency: usd)?.paise, 125);
      expect(Money.tryParse('50.000', currency: usd)?.paise, 5000);
      expect(Money.tryParse('12.50', currency: usd)?.paise, 1250);
      expect(Money.tryParse('1.250.000', currency: usd)?.paise, 125000000);
    });

    test('tryParseTyped reads a decimal comma as a decimal (quick-add reply)',
        () {
      // Reported on a quick-add reply: 12,50 had posted ₹1,250.
      expect(Money.tryParseTyped('12,50')?.paise, 1250);
      expect(Money.tryParseTyped('12,5')?.paise, 1250);
      expect(Money.tryParseTyped('€ 7,99')?.paise, 799);
      expect(Money.tryParseTyped('1.234,56')?.paise, 123456);
      expect(Money.tryParseTyped('1.234.567')?.paise, 123456700);
      // Everything tryParse already read stays the same.
      expect(Money.tryParseTyped('12.50')?.paise, 1250);
      expect(Money.tryParseTyped('1,250')?.paise, 125000);
      expect(Money.tryParseTyped('1,25,000')?.paise, 12500000);
      expect(Money.tryParseTyped('1,25,000.50')?.paise, 12500050);
      expect(Money.tryParseTyped('1,250.50')?.paise, 125050);
      expect(Money.tryParseTyped('₹1250')?.paise, 125000);
      expect(Money.tryParseTyped('1.234')?.paise, Money.tryParse('1.234')?.paise);
      // The Rupiah has no cents, so a lone 1.234 is a thousand and more.
      expect(Money.tryParseTyped('1.234')?.paise, 123400);
      expect(Money.tryParseTyped('abc'), isNull);
      expect(Money.tryParseTyped(''), isNull);
    });

    test('comparison, negation and abs', () {
      expect(const Money(100) > const Money(50), isTrue);
      expect(-const Money(100), const Money(-100));
      expect(const Money(-100).abs, const Money(100));
      expect(const Money(-1).isNegative, isTrue);
      expect(const Money.zero().isZero, isTrue);
    });
  });

  group('MoneyFormat', () {
    test('formats the default Rupiah with Rp and no decimals', () {
      expect(MoneyFormat.currency.code, 'IDR');
      expect(MoneyFormat.symbol(Money.fromRupees(1250000)), 'Rp1.250.000');
      expect(MoneyFormat.symbol(Money.fromRupees(50000)), 'Rp50.000');
      expect(
        MoneyFormat.symbol(Money.fromRupees(50000)),
        isNot(contains(',00')),
      );
    });

    test('Rupiah groups with dots, other currencies keep their own', () {
      expect(
        MoneyFormat.symbol(Money.fromRupees(1250000000)),
        'Rp1.250.000.000',
      );
      expect(MoneyFormat.bare(Money.fromRupees(1250000)), '1.250.000');
      expect(MoneyFormat.signed(Money.fromRupees(52000)), '+Rp52.000');
      expect(MoneyFormat.signed(Money.fromRupees(-1250000)), '-Rp1.250.000');
      expect(MoneyFormat.compact(Money.fromRupees(1500)), 'Rp1,5\u00A0rb');
      expect(MoneyFormat.compactBare(Money.fromRupees(1500)), '1,5\u00A0rb');
      expect(
        MoneyFormat.symbolIn(Money.fromRupees(1234567), currencyForCode('INR')),
        '₹12,34,567.00',
      );
    });

    test('fractionStartIn finds a real decimal mark only', () {
      expect(MoneyFormat.fractionStartIn('Rp1.250.000', kDefaultCurrency), -1);
      expect(
        MoneyFormat.fractionStartIn(r'$1,250.50', currencyForCode('USD')),
        6,
      );
    });

    test('a decimal currency still shows its cents', () {
      expect(
        MoneyFormat.symbolIn(const Money(125050), currencyForCode('USD')),
        r'$1,250.50',
      );
    });

    test('signed prefixes direction', () {
      expect(MoneyFormat.signed(const Money(50000)), startsWith('+'));
      expect(MoneyFormat.signed(const Money(-50000)), startsWith('-'));
    });
  });
}
