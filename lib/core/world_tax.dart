import 'dart:math' as math;

import 'l10n/l10n.dart';
import 'money.dart';

/// Income tax helpers for More → Calculators → Income Tax. Each
/// country returns the same [TaxSummary] shape so one screen can render all
/// of them. Indonesia's PPh 21 lives here alongside the shared primitives.
///
/// Amounts are in the country's own major unit (rupiah, etc.) wrapped in
/// [Money] — `Money.fromRupees` just means "major units × 100".

/// One line of a [TaxSummary]: a tax (counted in the total) or an
/// informational row like a deduction or allowance (not counted).
class TaxLine {
  const TaxLine(this._label, this.amount, {this.isTax = true});

  final String _label;

  /// In the app's language (GitHub #191).
  String get label => tr(_label);
  final Money amount;
  final bool isTax;
}

class TaxSummary {
  const TaxSummary({
    required this.gross,
    required this.taxable,
    required this.lines,
    required this.marginalRatePct,
  });

  final Money gross;
  final Money taxable;
  final List<TaxLine> lines;

  /// Income tax on the next unit of income, 0–100 (payroll taxes excluded).
  final double marginalRatePct;

  Money get totalTax => lines
      .where((l) => l.isTax)
      .fold(const Money.zero(), (s, l) => s + l.amount);

  Money get afterTax => gross - totalTax;

  double get effectiveRatePct =>
      gross.isPositive ? totalTax.paise / gross.paise * 100 : 0;
}

Money _m(double v) => Money.fromRupees(v.roundToDouble());

double _slabTax(double income, List<(double, double)> slabs) {
  var tax = 0.0;
  var lower = 0.0;
  for (final (upper, rate) in slabs) {
    if (income <= lower) break;
    tax += (math.min(income, upper) - lower) * rate / 100;
    lower = upper;
  }
  return tax;
}

double _marginal(double Function(double) taxOf, double taxable) =>
    ((taxOf(taxable + 100) - taxOf(taxable)) / 100 * 100)
        .clamp(0, 100)
        .toDouble();


