import 'package:flutter/material.dart';

import '../../core/currency.dart';
import '../../core/money.dart';
import '../../core/world_tax.dart';
import 'calculator_widgets.dart';
import '../../core/l10n/l10n.dart';

/// Countries the Income Tax calculator covers. Currently only Indonesia (IDR).
/// [currencyCode] formats the results.
enum TaxCountry {
  indonesia('🇮🇩', 'Indonesia', 'IDR');

  const TaxCountry(this.flag, String label, this.currencyCode) : _label = label;

  final String flag;
  final String _label;
  String get label => tr(_label);
  final String currencyCode;

  Currency get currency => currencyForCode(currencyCode);

  String format(Money m) => MoneyFormat.forCurrency(m, currency);

  String get inputPrefix => '${currency.symbol} ';

  /// Always returns [indonesia] — the only supported country.
  static TaxCountry forCurrency(String code) => TaxCountry.indonesia;

  /// All offered countries (currently only Indonesia).
  static List<TaxCountry> offeredFor(String currencyCode) => values;

  String get footnote => switch (this) {
    TaxCountry.indonesia =>
      tr('Berdasarkan aturan PPh 21 terbaru (UU HPP, Pasal 17). '
          'Menggunakan PTKP dan tarif progresif berlaku. '
          'Perkiraan saja — konsultasikan dengan konsultan pajak atau DJP Online '
          'sebelum melaporkan SPT.'),
  };
}

/// Summary tiles + line-by-line breakdown shared by all tax body widgets.
class TaxSummaryView extends StatelessWidget {
  const TaxSummaryView({
    required this.summary,
    required this.country,
    super.key,
  });

  final TaxSummary summary;
  final TaxCountry country;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final fmt = country.format;
    final taxes = summary.lines.where((l) => l.isTax).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CalcResultCard(
          label: tr('Total tax (yearly)'),
          value: summary.totalTax,
          format: fmt,
          sub:
              tr('{0}% effective · '
              '{1}% marginal', [summary.effectiveRatePct.toStringAsFixed(1), summary.marginalRatePct.toStringAsFixed(0)]),
          parts: [
            CalcPart(tr('Take-home'), summary.afterTax, cs.primary),
            for (var i = 0; i < taxes.length; i++)
              CalcPart(taxes[i].label, taxes[i].amount, _taxColors[i % 3]),
          ],
        ),
        const SizedBox(height: 12),
        CalcBreakdownCard(
          rows: [
            CalcRow(tr('Gross income'), fmt(summary.gross)),
            for (final l in summary.lines.where((l) => !l.isTax))
              CalcRow(l.label, '− ${fmt(l.amount)}'),
            CalcRow(tr('Taxable income'), fmt(summary.taxable)),
            for (final l in taxes) CalcRow(l.label, fmt(l.amount)),
            CalcRow(tr('Total tax'), fmt(summary.totalTax), bold: true),
            CalcRow(tr('Take-home (yearly)'), fmt(summary.afterTax), bold: true),
            CalcRow(
              tr('Take-home (monthly)'),
              fmt(Money.fromPaise((summary.afterTax.paise / 12).round())),
            ),
          ],
        ),
      ],
    );
  }
}

const _taxColors = [Color(0xFFDC2626), Color(0xFFF97316), Color(0xFFD97706)];

class _Chips<T> extends StatelessWidget {
  const _Chips({
    required this.values,
    required this.selected,
    required this.label,
    required this.onSelected,
  });

  final List<T> values;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final v in values)
          ChoiceChip(
            label: Text(label(v)),
            selected: v == selected,
            onSelected: (_) => onSelected(v),
          ),
      ],
    ),
  );
}
