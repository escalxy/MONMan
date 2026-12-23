import 'package:flutter/material.dart';

import '../../core/calculators.dart';
import '../../core/money.dart';
import '../../core/theme/app_colors.dart';
import 'calculator_screen.dart' show formatInr;
import 'calculator_widgets.dart';
import 'world_tax_bodies.dart' show TaxCountry;
import '../../core/l10n/l10n.dart';

enum _TaxInputMode { bulanan, tahunan }

/// PPh 21 Indonesia: hitung pajak penghasilan karyawan tetap berdasarkan
/// UU HPP (tarif progresif 5–35%, biaya jabatan 5% maks Rp 6 jt/tahun).
class TaxCalculatorScreen extends StatelessWidget {
  const TaxCalculatorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return CalculatorScaffold(
      title: tr('PPh 21'),
      footnote: TaxCountry.indonesia.footnote,
      children: const [
        _IndonesiaTaxBody(),
      ],
    );
  }
}

class _IndonesiaTaxBody extends StatefulWidget {
  const _IndonesiaTaxBody();

  @override
  State<_IndonesiaTaxBody> createState() => _IndonesiaTaxBodyState();
}

class _IndonesiaTaxBodyState extends State<_IndonesiaTaxBody>
    with CalculatorFormMixin {
  var _ptkp = PtkpStatus.tk0;
  var _inputMode = _TaxInputMode.bulanan;

  /// Default: Rp 5.000.000/bulan (gaji rata-rata karyawan Indonesia).
  late final _gross = field('5000000');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    // Normalkan ke tahunan sebelum menghitung.
    final grossInput = moneyOf(_gross);
    final grossTahunan = _inputMode == _TaxInputMode.bulanan
        ? Money.fromPaise(grossInput.paise * 12)
        : grossInput;

    final result = PphDuaSatuCalculator.compute(
      grossTahunan: grossTahunan,
      ptkpStatus: _ptkp,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── Mode input: bulanan atau tahunan ─────────────────────────────
        CalcModeToggle(
          value: _inputMode,
          options: {
            _TaxInputMode.bulanan: tr('Per bulan'),
            _TaxInputMode.tahunan: tr('Per tahun'),
          },
          onChanged: (m) => setState(() => _inputMode = m),
        ),
        CalcField(
          controller: _gross,
          label: _inputMode == _TaxInputMode.bulanan
              ? tr('Penghasilan bruto/bulan')
              : tr('Penghasilan bruto/tahun'),
          prefix: MoneyFormat.inputPrefix,
        ),

        // ── Status PTKP ───────────────────────────────────────────────────
        CalcHeading(tr('Status PTKP')),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in PtkpStatus.values)
                ChoiceChip(
                  label: Text(p.label),
                  selected: _ptkp == p,
                  onSelected: (_) => setState(() => _ptkp = p),
                ),
            ],
          ),
        ),

        // ── Kartu hasil utama ─────────────────────────────────────────────
        const SizedBox(height: 4),
        CalcResultCard(
          label: tr('PPh 21 / tahun'),
          value: result.pphTahunan,
          format: formatInr,
          sub: tr('Efektif {0}%', [result.effectiveRatePct.toStringAsFixed(1)]),
          parts: [
            CalcPart(
              tr('Take home / tahun'),
              grossTahunan - result.pphTahunan,
              cs.primary,
            ),
            CalcPart(tr('PPh 21'), result.pphTahunan, AppColors.expense),
          ],
        ),

        // ── Rincian perhitungan ───────────────────────────────────────────
        const SizedBox(height: 12),
        CalcBreakdownCard(
          rows: [
            CalcRow(
              tr('Penghasilan bruto/tahun'),
              formatInr(result.grossTahunan),
            ),
            CalcRow(
              tr('Biaya jabatan (5%, maks Rp 6 jt)'),
              '− ${formatInr(result.biayaJabatan)}',
            ),
            CalcRow(
              tr('Penghasilan netto'),
              formatInr(result.penghasilanNetto),
            ),
            CalcRow(
              'PTKP (${_ptkp.label})',
              '− ${formatInr(result.ptkp)}',
            ),
            CalcRow(
              tr('PKP (Penghasilan Kena Pajak)'),
              formatInr(result.pkp),
              bold: true,
            ),
            CalcRow(
              tr('PPh 21 / tahun'),
              formatInr(result.pphTahunan),
              bold: true,
            ),
            CalcRow(tr('PPh 21 / bulan'), formatInr(result.pphBulanan)),
            CalcRow(
              tr('Take home / bulan'),
              formatInr(result.takeHomeBulanan),
            ),
          ],
        ),
      ],
    );
  }
}
