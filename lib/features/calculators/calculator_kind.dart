import 'package:flutter/material.dart';
import '../../core/l10n/l10n.dart';

/// Whether the Indonesia-only calculators — PPh 21, PPN, and deposito
/// berjangka — are offered. The app keeps no country, only the parent
/// currency the first-run country step set, so Rp stands for Indonesia.
bool indonesiaToolsFor(String currencyCode) => currencyCode == 'IDR';

/// The headings the Calculations page groups its calculators under.
enum CalculatorSection {
  grow('Save & grow'),
  borrow('Borrow'),
  tax('Tax');

  const CalculatorSection(String label) : _label = label;

  final String _label;
  String get label => tr(_label);
}

/// Every calculator on More → Calculations. Each one is a tile there and a
/// route at `/more/calculators/<name>`; add a value here and a case in
/// `CalculatorScreen` to ship a new one.
enum CalculatorKind {
  deposit(
    Icons.account_balance_outlined,
    'FD & RD',
    'Fixed & recurring deposit maturity',
    CalculatorSection.grow,
  ),
  loan(
    Icons.request_quote_outlined,
    'Loan EMI',
    'EMI, interest & schedule',
    CalculatorSection.borrow,
  ),
  incomeTax(
    Icons.receipt_outlined,
    'Income Tax',
    'PPh 21 & PPN',
    CalculatorSection.tax,
  ),
  sip(
    Icons.trending_up_rounded,
    'SIP & Lumpsum',
    'Mutual fund growth',
    CalculatorSection.grow,
  ),
  ppf(
    Icons.shield_outlined,
    'Deposito',
    'Deposito berjangka & tabungan',
    CalculatorSection.grow,
    indonesiaOnly: true,
  ),
  gst(
    Icons.percent_rounded,
    'PPN',
    'Tambah atau kurangi PPN',
    CalculatorSection.tax,
    indonesiaOnly: true,
  );

  const CalculatorKind(
    this.icon,
    String label,
    String subtitle,
    this.section, {
    this.indonesiaOnly = false,
  }) : _label = label,
       _subtitle = subtitle;

  final IconData icon;
  final String _label;
  String get label => tr(_label);
  final String _subtitle;
  String get subtitle => tr(_subtitle);
  final CalculatorSection section;

  /// Shown only where [indonesiaToolsFor] holds.
  final bool indonesiaOnly;

  /// [subtitle], minus Indonesia-only label where tools aren't offered.
  String subtitleFor({required bool indonesia}) =>
      this == incomeTax && !indonesia ? tr('Income Tax') : subtitle;

  String get route => '/more/calculators/$name';

  /// The calculators to offer, in order.
  static List<CalculatorKind> shownFor({required bool indonesia}) => [
    for (final k in values)
      if (indonesia || !k.indonesiaOnly) k,
  ];
}
