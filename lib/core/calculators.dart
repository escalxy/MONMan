import 'dart:math' as math;

import 'money.dart';
import '../core/l10n/l10n.dart';

/// Pure math behind the More → Calculators screens (FD, RD, SIP, lumpsum,
/// Deposito Berjangka, PPN, PPh 21 Indonesia). No widgets, no providers —
/// every screen reads its numbers from here so the tests pin the formulas,
/// not the UI.
///
/// Rates come in as plain percentages (`7.0` for 7%/year). Money goes in and
/// out as [Money]; `double` only appears for the rate/compounding step,
/// rounded back to the nearest paisa on the way out.

/// How often an FD credits interest into its own balance.
enum Compounding {
  monthly(12, 'Monthly'),
  quarterly(4, 'Quarterly'),
  halfYearly(2, 'Half-yearly'),
  yearly(1, 'Yearly');

  const Compounding(this.perYear, String label) : _label = label;
  final int perYear;
  final String _label;
  String get label => tr(_label);
}

/// What you put in, what it grew to, and the difference.
class GrowthResult {
  const GrowthResult({
    required this.invested,
    required this.maturity,
    this.tax = const Money.zero(),
  });

  final Money invested;

  /// Nilai jatuh tempo sebelum pajak (bruto).
  final Money maturity;

  /// Pajak bunga final yang dipotong (nol jika tidak dipotong).
  final Money tax;

  /// Bunga kotor (sebelum pajak).
  Money get returns => maturity - invested;

  /// Bunga bersih setelah pajak.
  Money get netInterest => returns - tax;

  /// Nilai jatuh tempo setelah pajak bunga.
  Money get netMaturity => maturity - tax;
}

/// Tarif pajak final atas bunga deposito/tabungan berjangka (20%).
const double kFinalInterestTaxRate = 0.20;

Money _finalInterestTax(Money interest, bool taxWithholding) {
  if (!taxWithholding || !interest.isPositive) return const Money.zero();
  return Money.fromPaise((interest.paise * kFinalInterestTaxRate).round());
}

class DepositCalculator {
  const DepositCalculator._();

  /// Fixed deposit: `P × (1 + r/n)^(n·t)`, with [months] as the tenure so a
  /// 1 year 6 month FD doesn't have to be typed as 1.5 years.
  ///
  /// Jika [taxWithholding] true (default), 20% bunga dipotong sebagai pajak
  /// final ([GrowthResult.tax]); `maturity` tetap nilai bruto.
  static GrowthResult fixedDeposit({
    required Money principal,
    required double annualRatePct,
    required int months,
    Compounding compounding = Compounding.quarterly,
    bool taxWithholding = true,
  }) {
    if (!principal.isPositive || months <= 0) {
      return GrowthResult(invested: principal, maturity: principal);
    }
    final n = compounding.perYear;
    final factor = math.pow(1 + annualRatePct / 100 / n, n * months / 12);
    final maturity = Money.fromPaise((principal.paise * factor).round());
    return GrowthResult(
      invested: principal,
      maturity: maturity,
      tax: _finalInterestTax(maturity - principal, taxWithholding),
    );
  }

  /// Recurring deposit, compounded quarterly — the method Indian banks and
  /// the post office use. Each monthly [installment] earns interest for the
  /// months it actually stays in: the first for all [months], the last for
  /// one. [taxWithholding] sama seperti [fixedDeposit].
  static GrowthResult recurringDeposit({
    required Money installment,
    required double annualRatePct,
    required int months,
    bool taxWithholding = true,
  }) {
    if (!installment.isPositive || months <= 0) {
      return const GrowthResult(invested: Money.zero(), maturity: Money.zero());
    }
    final q = annualRatePct / 100 / 4;
    var maturity = 0.0;
    for (var k = 1; k <= months; k++) {
      maturity += installment.paise * math.pow(1 + q, k / 3);
    }
    final invested = installment * months;
    final maturityMoney = Money.fromPaise(maturity.round());
    return GrowthResult(
      invested: invested,
      maturity: maturityMoney,
      tax: _finalInterestTax(maturityMoney - invested, taxWithholding),
    );
  }
}

class InvestmentCalculator {
  const InvestmentCalculator._();

  /// Monthly SIP, invested at the start of each month and compounded
  /// monthly at [annualReturnPct] / 12 — the same convention the AMC and
  /// broker SIP calculators use. [yearlyStepUpPct] raises the installment
  /// once a year (a 10% step-up turns ₹5,000 into ₹5,500 in year two).
  static GrowthResult sip({
    required Money monthly,
    required double annualReturnPct,
    required int years,
    double yearlyStepUpPct = 0,
  }) {
    if (!monthly.isPositive || years <= 0) {
      return const GrowthResult(invested: Money.zero(), maturity: Money.zero());
    }
    final i = annualReturnPct / 1200;
    var installment = monthly.paise.toDouble();
    var invested = 0.0;
    var balance = 0.0;
    for (var m = 0; m < years * 12; m++) {
      if (m > 0 && m % 12 == 0) installment *= 1 + yearlyStepUpPct / 100;
      invested += installment;
      balance = (balance + installment) * (1 + i);
    }
    return GrowthResult(
      invested: Money.fromPaise(invested.round()),
      maturity: Money.fromPaise(balance.round()),
    );
  }

  /// One-time investment compounded yearly: `P × (1 + r)^t`.
  static GrowthResult lumpsum({
    required Money principal,
    required double annualReturnPct,
    required int years,
  }) {
    if (!principal.isPositive || years <= 0) {
      return GrowthResult(invested: principal, maturity: principal);
    }
    final factor = math.pow(1 + annualReturnPct / 100, years);
    return GrowthResult(
      invested: principal,
      maturity: Money.fromPaise((principal.paise * factor).round()),
    );
  }

  /// Deposito berjangka (dahulu PPF): one deposit at the start of each year,
  /// interest compounded yearly. Returns the balance at the end of every
  /// year so the screen can show the growth, plus the maturity summary.
  static ({GrowthResult result, List<Money> yearEndBalances})
  depositoBerjangka({
    required Money yearlyDeposit,
    required double annualRatePct,
    required int years,
  }) {
    final balances = <Money>[];
    if (!yearlyDeposit.isPositive || years <= 0) {
      return (
        result: const GrowthResult(
          invested: Money.zero(),
          maturity: Money.zero(),
        ),
        yearEndBalances: balances,
      );
    }
    var balance = 0.0;
    for (var y = 0; y < years; y++) {
      balance = (balance + yearlyDeposit.paise) * (1 + annualRatePct / 100);
      balances.add(Money.fromPaise(balance.round()));
    }
    return (
      result: GrowthResult(
        invested: yearlyDeposit * years,
        maturity: balances.last,
      ),
      yearEndBalances: balances,
    );
  }
}

/// PPF's statutory yearly deposit ceiling.
const Money kPpfYearlyLimit = Money(15000000);

class PpnCalculator {
  const PpnCalculator._();

  /// Hitung PPN atau pajak konsumsi persentase lainnya.
  /// [inclusive] = [amount] sudah termasuk pajak; jika false, pajak
  /// ditambahkan di atas harga dasar.
  static ({Money base, Money tax, Money total}) compute({
    required Money amount,
    required double ratePct,
    required bool inclusive,
  }) {
    if (inclusive) {
      final base = Money.fromPaise(
        (amount.paise * 100 / (100 + ratePct)).round(),
      );
      return (base: base, tax: amount - base, total: amount);
    }
    final tax = Money.fromPaise((amount.paise * ratePct / 100).round());
    return (base: amount, tax: tax, total: amount + tax);
  }
}

// ── PPh 21 Indonesia ─────────────────────────────────────────────────────────

/// Status PTKP (Penghasilan Tidak Kena Pajak) sesuai PMK terbaru.
/// TK = Tidak Kawin, K = Kawin. Angka = jumlah tanggungan keluarga (0–3).
enum PtkpStatus {
  tk0('TK/0', 54000000),
  tk1('TK/1', 58500000),
  tk2('TK/2', 63000000),
  tk3('TK/3', 67500000),
  k0('K/0', 58500000),
  k1('K/1', 63000000),
  k2('K/2', 67500000),
  k3('K/3', 72000000);

  const PtkpStatus(this.label, int ptkpRupiah) : _ptkpRupiah = ptkpRupiah;

  final String label;
  final int _ptkpRupiah;

  /// Nilai PTKP dalam [Money].
  Money get ptkp => Money.fromRupees(_ptkpRupiah.toDouble());
}

/// Hasil perhitungan PPh 21 tahunan karyawan tetap.
class PphDuaSatuResult {
  const PphDuaSatuResult({
    required this.grossTahunan,
    required this.biayaJabatan,
    required this.penghasilanNetto,
    required this.ptkp,
    required this.pkp,
    required this.pphTahunan,
  });

  /// Penghasilan bruto setahun (input).
  final Money grossTahunan;

  /// Biaya jabatan: 5% × bruto, maksimal Rp 6.000.000/tahun.
  final Money biayaJabatan;

  /// Penghasilan netto = bruto − biaya jabatan.
  final Money penghasilanNetto;

  /// PTKP sesuai status yang dipilih.
  final Money ptkp;

  /// PKP (Penghasilan Kena Pajak) = netto − PTKP, minimal 0.
  final Money pkp;

  /// PPh 21 terutang per tahun.
  final Money pphTahunan;

  /// PPh 21 yang dipotong per bulan (pphTahunan ÷ 12).
  Money get pphBulanan =>
      Money.fromPaise((pphTahunan.paise / 12).round());

  /// Gaji bersih per bulan = (bruto tahunan ÷ 12) − PPh 21 bulanan.
  Money get takeHomeBulanan =>
      Money.fromPaise((grossTahunan.paise / 12).round()) - pphBulanan;

  /// Tarif efektif PPh terhadap penghasilan bruto (0–100).
  double get effectiveRatePct =>
      grossTahunan.isPositive
          ? pphTahunan.paise / grossTahunan.paise * 100
          : 0;
}

/// PPh 21 karyawan tetap berdasarkan tarif UU HPP (UU No. 7/2021, Pasal 17
/// UU PPh). Hanya untuk penghasilan dari pekerjaan; penghasilan lain
/// (dividen, bunga, royalti) dikenakan tarif berbeda.
class PphDuaSatuCalculator {
  const PphDuaSatuCalculator._();

  /// Tarif progresif UU HPP, berlaku mulai 2022.
  static const _slabs = <(double, double)>[
    (60000000, 5),
    (250000000, 15),
    (500000000, 25),
    (5000000000, 30),
    (double.infinity, 35),
  ];

  static const _biayaJabatanPct = 5.0;
  static const _biayaJabatanMaxTahunan = 6000000.0;

  /// Hitung PPh 21 tahunan karyawan tetap.
  ///
  /// [grossTahunan] = total penghasilan bruto setahun (gaji pokok + tunjangan
  /// tetap × 12). [ptkpStatus] = status keluarga untuk batas bebas pajak.
  static PphDuaSatuResult compute({
    required Money grossTahunan,
    required PtkpStatus ptkpStatus,
  }) {
    final bruto = grossTahunan.rupees;
    if (bruto <= 0) {
      final zero = const Money.zero();
      return PphDuaSatuResult(
        grossTahunan: grossTahunan,
        biayaJabatan: zero,
        penghasilanNetto: zero,
        ptkp: ptkpStatus.ptkp,
        pkp: zero,
        pphTahunan: zero,
      );
    }
    final biayaJabatan =
        math.min(bruto * _biayaJabatanPct / 100, _biayaJabatanMaxTahunan);
    final netto = bruto - biayaJabatan;
    final ptkpRupees = ptkpStatus.ptkp.rupees;
    final pkp = math.max(0.0, netto - ptkpRupees);
    final pph = _pphSlab(pkp);

    return PphDuaSatuResult(
      grossTahunan: grossTahunan,
      biayaJabatan: Money.fromRupees(biayaJabatan.roundToDouble()),
      penghasilanNetto: Money.fromRupees(netto.roundToDouble()),
      ptkp: ptkpStatus.ptkp,
      pkp: Money.fromRupees(pkp.roundToDouble()),
      pphTahunan: Money.fromRupees(pph.roundToDouble()),
    );
  }

  static double _pphSlab(double pkp) {
    var tax = 0.0;
    var lower = 0.0;
    for (final (upper, rate) in _slabs) {
      if (pkp <= lower) break;
      tax += (math.min(pkp, upper) - lower) * rate / 100;
      lower = upper;
    }
    return tax;
  }
}
