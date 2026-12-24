import 'package:flutter_test/flutter_test.dart';
import 'package:monman/core/calculators.dart';
import 'package:monman/core/money.dart';
import 'package:monman/features/calculators/world_tax_bodies.dart';

Money m(num v) => Money.fromRupees(v);

void main() {
  test('income tax supports Indonesia only', () {
    expect(TaxCountry.values, [TaxCountry.indonesia]);
    expect(TaxCountry.indonesia.currencyCode, 'IDR');
  });

  test('PPh 21 applies PTKP and progressive rate', () {
    final result = PphDuaSatuCalculator.compute(
      grossTahunan: m(120000000),
      ptkpStatus: PtkpStatus.tk0,
    );

    expect(result.biayaJabatan, m(6000000));
    expect(result.penghasilanNetto, m(114000000));
    expect(result.ptkp, m(54000000));
    expect(result.pkp, m(60000000));
    expect(result.pphTahunan, m(3000000));
    expect(result.pphBulanan, m(250000));
    expect(result.takeHomeBulanan, m(9750000));
    expect(result.effectiveRatePct, closeTo(2.5, 0.01));
  });
}
