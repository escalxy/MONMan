import 'package:flutter_test/flutter_test.dart';
import 'package:monman/core/calculators.dart';
import 'package:monman/core/money.dart';
import 'package:monman/core/world_tax.dart';

Money r(num rupees) => Money.fromRupees(rupees);

void main() {
  group('DepositCalculator', () {
    test('FD compounds quarterly: 1L at 7% for 5 years', () {
      final res = DepositCalculator.fixedDeposit(
        principal: r(100000),
        annualRatePct: 7,
        months: 60,
      );
      expect(res.maturity, const Money(14147782));
      expect(res.returns, const Money(4147782));
    });

    test('RD: 5,000/month at 7% for 12 months, quarterly compounding', () {
      final res = DepositCalculator.recurringDeposit(
        installment: r(5000),
        annualRatePct: 7,
        months: 12,
      );
      expect(res.invested, r(60000));
      expect(res.maturity, const Money(6231066));
    });

    test('pajak bunga final 20% dipotong dari bunga, maturity tetap bruto', () {
      // Bunga bruto 4.147.782 paise × 20% = 829.556,4 → 829.556 paise.
      final res = DepositCalculator.fixedDeposit(
        principal: r(100000),
        annualRatePct: 7,
        months: 60,
      );
      expect(res.tax, const Money(829556));
      expect(res.netInterest, const Money(3318226)); // 4147782 − 829556
      expect(res.netMaturity, const Money(14147782 - 829556));
    });

    test('zero tenure returns the principal untouched', () {
      final res = DepositCalculator.fixedDeposit(
        principal: r(1000),
        annualRatePct: 7,
        months: 0,
      );
      expect(res.maturity, r(1000));
    });
  });

  group('InvestmentCalculator', () {
    test('SIP: 5,000/month at 12% for 10 years', () {
      final res = InvestmentCalculator.sip(
        monthly: r(5000),
        annualReturnPct: 12,
        years: 10,
      );
      expect(res.invested, r(600000));
      expect(res.maturity, const Money(116169538));
    });

    test('SIP step-up invests more each year', () {
      final res = InvestmentCalculator.sip(
        monthly: r(5000),
        annualReturnPct: 12,
        years: 2,
        yearlyStepUpPct: 10,
      );
      expect(res.invested, r(5000 * 12 + 5500 * 12));
    });

    test('lumpsum: 1L at 12% for 10 years', () {
      final res = InvestmentCalculator.lumpsum(
        principal: r(100000),
        annualReturnPct: 12,
        years: 10,
      );
      expect(res.maturity, const Money(31058482));
    });

    test('deposito berjangka: 1.5L/year at 7.1% for 15 years', () {
      final deposito = InvestmentCalculator.depositoBerjangka(
        yearlyDeposit: r(150000),
        annualRatePct: 7.1,
        years: 15,
      );
      expect(deposito.yearEndBalances, hasLength(15));
      expect(deposito.result.invested, r(2250000));
      expect(deposito.result.maturity, const Money(406820922));
    });
  });

  group('PpnCalculator (PPN)', () {
    test('tambah PPN 11% ke Rp 1.000.000', () {
      final g = PpnCalculator.compute(
        amount: r(1000000),
        ratePct: 11,
        inclusive: false,
      );
      expect(g.base, r(1000000));
      expect(g.tax, r(110000)); // 1.000.000 × 11%
      expect(g.total, r(1110000));
    });

    test('kurangi PPN 11% dari harga inklusif Rp 1.110.000', () {
      final g = PpnCalculator.compute(
        amount: r(1110000),
        ratePct: 11,
        inclusive: true,
      );
      expect(g.base, r(1000000)); // 1.110.000 × 100 / 111
      expect(g.tax, r(110000));
      expect(g.total, r(1110000));
    });

    test('tarif kustom 12%: tambah dan kurangi', () {
      final add = PpnCalculator.compute(
        amount: r(1000000),
        ratePct: 12,
        inclusive: false,
      );
      expect(add.tax, r(120000));
      expect(add.total, r(1120000));

      final extract = PpnCalculator.compute(
        amount: r(1120000),
        ratePct: 12,
        inclusive: true,
      );
      expect(extract.base, r(1000000)); // 1.120.000 × 100 / 112
      expect(extract.tax, r(120000));
    });

    test('tarif lain (18%) tetap dihitung benar', () {
      final g = PpnCalculator.compute(
        amount: r(1000),
        ratePct: 18,
        inclusive: false,
      );
      expect(g.tax, r(180));
      expect(g.total, r(1180));
      final back = PpnCalculator.compute(
        amount: r(1180),
        ratePct: 18,
        inclusive: true,
      );
      expect(back.base, r(1000));
      expect(back.tax, r(180));
    });

    test('tarif 0% tidak menambah pajak', () {
      final add = PpnCalculator.compute(
        amount: r(500000),
        ratePct: 0,
        inclusive: false,
      );
      expect(add.tax, const Money.zero());
      expect(add.total, r(500000));
      final extract = PpnCalculator.compute(
        amount: r(500000),
        ratePct: 0,
        inclusive: true,
      );
      expect(extract.base, r(500000));
      expect(extract.tax, const Money.zero());
    });

    test('pembulatan ke paise terdekat saat tambah PPN', () {
      // 1001 paise × 11% = 110,11 → 110; total 1111.
      final g = PpnCalculator.compute(
        amount: const Money(1001),
        ratePct: 11,
        inclusive: false,
      );
      expect(g.tax, const Money(110));
      expect(g.total, const Money(1111));
      // 50 paise × 11% = 5,5 → dibulatkan ke atas menjadi 6.
      final half = PpnCalculator.compute(
        amount: const Money(50),
        ratePct: 11,
        inclusive: false,
      );
      expect(half.tax, const Money(6));
      expect(half.total, const Money(56));
    });

    test('pembulatan saat kurangi PPN: dasar + pajak selalu = total', () {
      // 1111 × 100 / 111 = 1000,90 → dasar 1001; pajak 1111 − 1001 = 110.
      final g = PpnCalculator.compute(
        amount: const Money(1111),
        ratePct: 11,
        inclusive: true,
      );
      expect(g.base, const Money(1001));
      expect(g.tax, const Money(110));
      expect(g.base + g.tax, g.total);
    });

    test('jumlah nol menghasilkan nol', () {
      for (final inclusive in [false, true]) {
        final g = PpnCalculator.compute(
          amount: const Money.zero(),
          ratePct: 11,
          inclusive: inclusive,
        );
        expect(g.base, const Money.zero());
        expect(g.tax, const Money.zero());
        expect(g.total, const Money.zero());
      }
    });

    test('jumlah besar: Rp 1 triliun', () {
      // 1e12 rupiah = 1e14 paise; × 11% = 1,1e13 paise.
      final g = PpnCalculator.compute(
        amount: r(1000000000000),
        ratePct: 11,
        inclusive: false,
      );
      expect(g.tax, const Money(11000000000000));
      expect(g.total, const Money(111000000000000));
    });
  });

  group('PtkpStatus', () {
    test('nilai PTKP per status', () {
      expect(PtkpStatus.tk0.ptkp, r(54000000));
      expect(PtkpStatus.tk1.ptkp, r(58500000)); // +4.500.000 per tanggungan
      expect(PtkpStatus.tk2.ptkp, r(63000000));
      expect(PtkpStatus.tk3.ptkp, r(67500000));
      expect(PtkpStatus.k0.ptkp, r(58500000)); // +4.500.000 kawin
      expect(PtkpStatus.k1.ptkp, r(63000000));
      expect(PtkpStatus.k2.ptkp, r(67500000));
      expect(PtkpStatus.k3.ptkp, r(72000000));
    });

    test('label status', () {
      expect(PtkpStatus.tk0.label, 'TK/0');
      expect(PtkpStatus.k3.label, 'K/3');
    });
  });

  group('PphDuaSatuCalculator (PPh 21)', () {
    PphDuaSatuResult pph(num bruto, [PtkpStatus s = PtkpStatus.tk0]) =>
        PphDuaSatuCalculator.compute(grossTahunan: r(bruto), ptkpStatus: s);

    test('penghasilan kecil di atas PTKP: lapisan 5%', () {
      final t = pph(60000000);
      expect(t.biayaJabatan, r(3000000)); // 5% × 60 jt
      expect(t.penghasilanNetto, r(57000000)); // 60 jt − 3 jt
      expect(t.ptkp, r(54000000));
      expect(t.pkp, r(3000000)); // 57 jt − 54 jt
      expect(t.pphTahunan, r(150000)); // 3 jt × 5%
    });

    test('penghasilan rendah (30 jt/tahun): pajak nol', () {
      final t = pph(30000000);
      expect(t.biayaJabatan, r(1500000)); // 5% × 30 jt
      expect(t.penghasilanNetto, r(28500000));
      expect(t.pkp, const Money.zero());
      expect(t.pphTahunan, const Money.zero());
    });

    test('penghasilan nol atau negatif: semua nol', () {
      for (final v in [0, -1000000]) {
        final t = pph(v);
        expect(t.biayaJabatan, const Money.zero());
        expect(t.pkp, const Money.zero());
        expect(t.pphTahunan, const Money.zero());
        expect(t.effectiveRatePct, 0);
      }
    });

    test('biaya jabatan 5% dibatasi Rp 6.000.000 per tahun', () {
      expect(pph(100000000).biayaJabatan, r(5000000)); // 5% × 100 jt
      expect(pph(120000000).biayaJabatan, r(6000000)); // tepat di batas
      expect(pph(500000000).biayaJabatan, r(6000000)); // dibatasi
    });

    test('lapisan 5%: PKP tepat Rp 60.000.000', () {
      // Bruto 120 jt → biaya jabatan 6 jt → netto 114 jt → PKP 114−54 = 60 jt.
      final t = pph(120000000);
      expect(t.penghasilanNetto, r(114000000));
      expect(t.pkp, r(60000000));
      expect(t.pphTahunan, r(3000000)); // 60 jt × 5%
    });

    test('lapisan 5% ke 15%: Rp 1 di atas batas 60 jt', () {
      // PKP 60.000.001 → 3.000.000 + 1 × 15% = 3.000.000,15 → Rp 3.000.000.
      final t = pph(120000001);
      expect(t.pkp, r(60000001));
      expect(t.pphTahunan, r(3000000));
    });

    test('lapisan 15%: PKP 60.000.100', () {
      // 3.000.000 + 100 × 15% = 3.000.015.
      final t = pph(120000100);
      expect(t.pkp, r(60000100));
      expect(t.pphTahunan, r(3000015));
    });

    test('lapisan 15%: PKP tepat Rp 250.000.000', () {
      // Bruto 310 jt → netto 304 jt → PKP 250 jt.
      // 60 jt × 5% + 190 jt × 15% = 3.000.000 + 28.500.000 = 31.500.000.
      final t = pph(310000000);
      expect(t.pkp, r(250000000));
      expect(t.pphTahunan, r(31500000));
    });

    test('lapisan 25%: PKP 250.000.100', () {
      // 31.500.000 + 100 × 25% = 31.500.025.
      final t = pph(310000100);
      expect(t.pkp, r(250000100));
      expect(t.pphTahunan, r(31500025));
    });

    test('lapisan 25%: bruto 360 jt (PKP 300 jt)', () {
      // Netto 354 jt, PKP 300 jt.
      // 3.000.000 + 28.500.000 + 50 jt × 25% (12.500.000) = 44.000.000.
      final t = pph(360000000);
      expect(t.pkp, r(300000000));
      expect(t.pphTahunan, r(44000000));
    });

    test('lapisan 25% ke 30%: PKP tepat 500 jt dan Rp 100 di atasnya', () {
      // Bruto 560 jt → netto 554 jt → PKP 500 jt.
      // 31.500.000 + 250 jt × 25% (62.500.000) = 94.000.000.
      final t = pph(560000000);
      expect(t.pkp, r(500000000));
      expect(t.pphTahunan, r(94000000));
      // PKP 500.000.100 → + 100 × 30% = 30.
      expect(pph(560000100).pphTahunan, r(94000030));
    });

    test('lapisan 30% ke 35%: PKP tepat 5 miliar dan Rp 100 di atasnya', () {
      // Bruto 5,06 miliar → netto 5,054 miliar → PKP 5 miliar.
      // 94.000.000 + 4,5 miliar × 30% (1.350.000.000) = 1.444.000.000.
      final t = pph(5060000000);
      expect(t.pkp, r(5000000000));
      expect(t.pphTahunan, r(1444000000));
      // PKP 5.000.000.100 → + 100 × 35% = 35.
      expect(pph(5060000100).pphTahunan, r(1444000035));
    });

    test('status PTKP berbeda memberi PKP dan pajak berbeda', () {
      // Bruto 120 jt → netto 114 jt, semua di lapisan 5%.
      final tk0 = pph(120000000, PtkpStatus.tk0);
      final k0 = pph(120000000, PtkpStatus.k0);
      final tk3 = pph(120000000, PtkpStatus.tk3);
      final k1 = pph(120000000, PtkpStatus.k1);
      final k3 = pph(120000000, PtkpStatus.k3);
      expect(tk0.pkp, r(60000000)); // 114 − 54
      expect(tk0.pphTahunan, r(3000000));
      expect(k0.pkp, r(55500000)); // 114 − 58,5
      expect(k0.pphTahunan, r(2775000)); // 55,5 jt × 5%
      expect(tk3.pkp, r(46500000)); // 114 − 67,5
      expect(tk3.pphTahunan, r(2325000)); // 46,5 jt × 5%
      expect(k1.pkp, r(51000000)); // 114 − 63
      expect(k1.pphTahunan, r(2550000)); // 51 jt × 5%
      expect(k3.pkp, r(42000000)); // 114 − 72
      expect(k3.pphTahunan, r(2100000)); // 42 jt × 5%
    });

    test('status dengan PTKP sama menghasilkan pajak sama', () {
      expect(
        pph(120000000, PtkpStatus.tk1).pphTahunan,
        pph(120000000, PtkpStatus.k0).pphTahunan,
      );
    });

    test('PTKP lebih besar dari netto: PKP dibatasi nol', () {
      final t = pph(60000000, PtkpStatus.k3); // netto 57 jt < 72 jt
      expect(t.pkp, const Money.zero());
      expect(t.pphTahunan, const Money.zero());
    });

    test('bulanan = tahunan ÷ 12 dan gaji bersih bulanan', () {
      // Bruto 120 jt, pajak 3.000.000/tahun.
      final t = pph(120000000);
      expect(t.pphBulanan, r(250000)); // 3.000.000 ÷ 12
      expect(t.takeHomeBulanan, r(9750000)); // 10.000.000 − 250.000
      expect(t.pphBulanan * 12, t.pphTahunan);
    });

    test('bulanan untuk pajak Rp 31.500.000', () {
      final t = pph(310000000);
      expect(t.pphBulanan, r(2625000)); // 31.500.000 ÷ 12
      // Dalam paise: bruto 31.000.000.000 ÷ 12 = 2.583.333.333,3 → 2.583.333.333;
      // dikurangi PPh bulanan 262.500.000 paise.
      expect(t.takeHomeBulanan, const Money(2583333333 - 262500000));
    });

    test('tarif efektif terhadap bruto', () {
      // 3.000.000 ÷ 120.000.000 × 100 = 2,5%.
      expect(pph(120000000).effectiveRatePct, closeTo(2.5, 1e-9));
      // 31.500.000 ÷ 310.000.000 × 100 = 10,1612...%.
      expect(pph(310000000).effectiveRatePct, closeTo(10.16129, 1e-4));
      expect(pph(30000000).effectiveRatePct, 0);
    });
  });

  group('TaxSummary', () {
    test('totalTax hanya menghitung baris pajak', () {
      final s = TaxSummary(
        gross: r(100000000),
        taxable: r(40000000),
        lines: [
          TaxLine('PPh 21', r(2000000)),
          TaxLine('PTKP', r(54000000), isTax: false),
        ],
        marginalRatePct: 5,
      );
      expect(s.totalTax, r(2000000));
      expect(s.afterTax, r(98000000));
      expect(s.effectiveRatePct, closeTo(2, 1e-9)); // 2 jt / 100 jt
      expect(s.marginalRatePct, 5);
    });

    test('tarif efektif nol jika bruto nol', () {
      final s = TaxSummary(
        gross: const Money.zero(),
        taxable: const Money.zero(),
        lines: const [],
        marginalRatePct: 0,
      );
      expect(s.effectiveRatePct, 0);
      expect(s.totalTax, const Money.zero());
    });
  });
}
