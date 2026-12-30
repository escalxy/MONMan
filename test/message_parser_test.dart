import 'package:flutter_test/flutter_test.dart';
import 'package:monman/core/money.dart';
import 'package:monman/data/tables.dart';
import 'package:monman/features/message_capture/notification_bridge.dart';
import 'package:monman/features/message_capture/notification_message.dart';
import 'package:monman/features/message_capture/parser/bank_message.dart';
import 'package:monman/features/message_capture/parser/bank_templates.dart';
import 'package:monman/features/message_capture/parser/message_parser.dart';

const parser = MessageParser();

ParseResult run(String body, {String sender = 'AD-BANKXX'}) => parser.parse(
      RawMessage(body: body, sender: sender, receivedAt: DateTime(2026, 7, 9)),
    );

ParsedMessage ok(String body, {String sender = 'AD-BANKXX'}) {
  final r = run(body, sender: sender);
  expect(r, isA<ParsedMessage>(), reason: 'expected a parse, got $r');
  return r as ParsedMessage;
}

RejectReason rejected(String body, {String sender = 'AD-BANKXX'}) {
  final r = run(body, sender: sender);
  expect(r, isA<Rejected>(), reason: 'expected a reject, got $r');
  return (r as Rejected).reason;
}

/// Parses a capture the way the app does, through [rawMessageFor].
void expectNotification({
  required String package,
  required String title,
  required String text,
  required int rupiah,
  required TxDirection direction,
  String? merchant,
  String? accountHint,
  String? reference,
}) {
  final r = parser.parse(
    rawMessageFor(
      BankNotification(
        packageName: package,
        title: title,
        text: text,
        postTime: DateTime(2026, 12, 31),
      ),
    ),
  );
  expect(r, isA<ParsedMessage>(), reason: 'expected a parse, got $r');
  final p = r as ParsedMessage;
  expect(p.amount, Money.fromRupees(rupiah));
  expect(p.currency, 'IDR');
  expect(p.direction, direction);
  expect(p.merchant, merchant);
  expect(p.accountHint, accountHint);
  expect(p.reference, reference);
}

void main() {
  group('generic English bank SMS', () {
    test('parses a UPI debit', () {
      final p = ok(
        'Rs.500.00 debited from A/c XXXX1234 on 05-07-26 to VPA ram@okaxis '
        '(UPI Ref no 123456789012). -XYZ Bank',
      );
      expect(p.amount, Money.fromRupees(500));
      expect(p.direction, TxDirection.debit);
      expect(p.accountHint, '1234');
      expect(p.merchant, 'ram@okaxis');
      expect(p.reference, '123456789012');
      expect(p.confidence, greaterThanOrEqualTo(kAutoApproveMinConfidence));
    });

    test('parses a credit with available balance', () {
      final p = ok(
        'Dear Customer, Rs 2,000.00 credited to your A/c XX1234 on 01-07-26. '
        'Avl Bal Rs 5,000.00 -XYZ',
      );
      expect(p.amount, Money.fromRupees(2000));
      expect(p.direction, TxDirection.credit);
      expect(p.availableBalance, Money.fromRupees(5000));
    });

    test('the balance is never mistaken for the transaction amount', () {
      final p = ok(
        'Rs.150.00 debited from A/c XX9876. Avl Bal Rs.12,345.67',
      );
      expect(p.amount, Money.fromRupees(150),
          reason: 'must pick the txn amount, not the balance');
      expect(p.availableBalance, Money.fromRupees(12345.67));
    });
  });

  group('noise must be discarded — booking these invents money', () {
    test('OTP', () {
      expect(rejected('123456 is your OTP for txn of Rs.500. Do not share.'),
          RejectReason.otp);
    });

    test('declined transaction never becomes an expense', () {
      expect(
        rejected('Your txn of Rs.2000 at AMAZON on A/c XX1234 was declined.'),
        RejectReason.declined,
      );
    });

    test('failed transaction', () {
      expect(
        rejected('Rs.999 debit from A/c XX1234 failed due to insufficient balance.'),
        RejectReason.declined,
      );
    });

    test('balance enquiry is not a transaction', () {
      expect(
        rejected('Your A/c XX1234 balance is Rs.5,000.00 as on 09-07-26.'),
        RejectReason.balanceOnly,
      );
    });

    test('promotional with an amount but no account', () {
      expect(
        rejected('Get a pre-approved loan offer of Rs.50,000! Click here. T&C apply'),
        RejectReason.promotional,
      );
    });

    test('message with no amount at all', () {
      expect(rejected('Your account statement is ready.'), RejectReason.noAmount);
    });
  });

  group('direction', () {
    test('refund is money IN, not an expense', () {
      final p = ok('Rs.300 refunded to your A/c XX1234 for order #A12.');
      expect(p.direction, TxDirection.credit);
    });

    test('reversal is money IN', () {
      final p = ok('Rs.750.00 reversed to A/c XX1234 on 08-07-26.');
      expect(p.direction, TxDirection.credit);
    });

    test('the first verb wins on mixed wording', () {
      final p = ok(
        'Rs.100.00 debited from A/c XX1234. Avl Bal Rs.400. Amount credited to merchant.',
      );
      expect(p.direction, TxDirection.debit);
    });

    test('withdrawal is a debit', () {
      final p = ok('Rs.2000 withdrawn from A/c XX1234 at ATM.');
      expect(p.direction, TxDirection.debit);
    });
  });

  group('amount formats', () {
    test('handles Rs. INR and the rupee glyph', () {
      expect(ok('Rs.1234.56 debited from A/c XX1111').amount,
          Money.fromRupees(1234.56));
      expect(ok('INR 1,00,000 credited to A/c XX1111').amount,
          Money.fromRupees(100000));
      expect(ok('₹99 debited from A/c XX1111').amount, Money.fromRupees(99));
    });

    test('paise never drift', () {
      expect(ok('Rs.0.01 debited from A/c XX1111').amount.paise, 1);
      expect(ok('Rs.19.99 debited from A/c XX1111').amount.paise, 1999);
    });
  });

  group('account hint', () {
    test('extracts last four from several shapes', () {
      expect(ok('Rs.10 debited from A/c XXXX4321').accountHint, '4321');
      expect(ok('Rs.10 debited from A/C no. XX8765').accountHint, '8765');
      expect(ok('Rs.10 spent on Card ending 5678').accountHint, '5678');
      expect(ok('Rs.10 debited from ac ***2468').accountHint, '2468');
    });
  });

  group('confidence gates auto-approve', () {
    test('a bare message from an unknown sender cannot auto-post', () {
      final p = ok('Rs.500 debited', sender: '9876543210');
      expect(p.confidence, lessThan(kAutoApproveMinConfidence),
          reason: 'no account, no ref, personal sender → must go to inbox');
    });

    test('a full bank message can auto-post', () {
      final p = ok(
        'Rs.250.00 debited from A/c XX1234 at SWIGGY on 09-07-26. '
        'Ref no 998877665544. Avl Bal Rs.3,000.00',
      );
      expect(p.confidence, greaterThanOrEqualTo(kAutoApproveMinConfidence));
      expect(p.merchant, isNotNull);
    });
  });

  group('sender classification', () {
    test('bank short codes recognised', () {
      expect(MessageParser.looksLikeBankSender('AD-BANKXX'), isTrue);
      expect(MessageParser.looksLikeBankSender('VM-BANKYY'), isTrue);
      expect(MessageParser.looksLikeBankSender('BANKXX'), isTrue);
    });

    test('a phone number is a person, not a bank', () {
      expect(MessageParser.looksLikeBankSender('9876543210'), isFalse);
      expect(MessageParser.looksLikeBankSender('+919876543210'), isFalse);
    });
  });

  group('Indonesian bank & e-wallet messages', () {
    ParsedMessage id(String body, String sender) => ok(body, sender: sender);

    test('transfer masuk, Rp 1.500.000,00 → credit 1500000 IDR', () {
      final p = id(
        'BCA: Transfer masuk Rp 1.500.000,00 dari BUDI SANTOSO ke rek '
        '1234567890 pada 24/12 10:15.',
        'BCA',
      );
      expect(p.amount, Money.fromRupees(1500000));
      expect(p.currency, 'IDR');
      expect(p.direction, TxDirection.credit);
      expect(p.accountHint, '7890');
      expect(p.merchant, 'BUDI SANTOSO');
    });

    test('pembayaran Rp50.000, saldo is not the amount', () {
      final p = id(
        'Pembayaran Rp50.000 di INDOMARET berhasil. Saldo Rp 1.234.567',
        'BCA',
      );
      expect(p.amount, Money.fromRupees(50000));
      expect(p.direction, TxDirection.debit);
      expect(p.merchant, 'INDOMARET');
      expect(p.availableBalance, Money.fromRupees(1234567));
    });

    test('top up is an expense', () {
      final p = id('DANA: Top up Rp100.000 berhasil', 'DANA');
      expect(p.amount, Money.fromRupees(100000));
      expect(p.direction, TxDirection.debit);
    });

    test('cashback is income', () {
      final p = id('Cashback Rp5.000 dari GoPay', 'GoPay');
      expect(p.amount, Money.fromRupees(5000));
      expect(p.direction, TxDirection.credit);
    });

    test('tarik tunai with IDR and no separators', () {
      final p = id('Livin by Mandiri: Tarik tunai IDR 250000 di ATM', 'LIVIN');
      expect(p.amount, Money.fromRupees(250000));
      expect(p.direction, TxDirection.debit);
    });

    test('transfer keluar to a payee', () {
      final p = id(
        'BRImo: Transfer keluar Rp 2.000.000,00 ke GOPAY pada 24/12.',
        'BRImo',
      );
      expect(p.amount, Money.fromRupees(2000000));
      expect(p.direction, TxDirection.debit);
      expect(p.merchant, 'GOPAY');
    });

    test('IDR with comma thousands and dot decimals', () {
      final p = id('IDR 1,500,000.00 diterima', 'BNI');
      expect(p.amount, Money.fromRupees(1500000));
      expect(p.currency, 'IDR');
      expect(p.direction, TxDirection.credit);
    });

    test('Rp. with a dot and a space', () {
      expect(id('Rp. 1.250.000 diterima', 'BCA').amount,
          Money.fromRupees(1250000));
    });

    test('legacy Rs. stays INR and unchanged', () {
      final p = ok('Rs.500.00 debited from A/c XXXX1234');
      expect(p.amount, Money.fromRupees(500));
      expect(p.currency, 'INR');
    });

    test('kartu kredit names a card, not a direction', () {
      final p = id('Pembayaran kartu kredit Rp 300.000 berhasil', 'BCA');
      expect(p.direction, TxDirection.debit);
    });

    test('a specific verb beats a bare "masuk"', () {
      expect(id('Top up Rp50.000 berhasil, saldo masuk', 'OVO').direction,
          TxDirection.debit);
      expect(id('Rp 75.000 masuk ke rekening Anda', 'BCA').direction,
          TxDirection.credit);
    });

    test('OTP, promo, balance-only and failed are not transactions', () {
      expect(rejected('Kode OTP BCA Anda 123456. Jangan bagikan kepada siapapun.',
              sender: 'BCA'),
          RejectReason.otp);
      expect(
          rejected(
              'Promo kartu kredit BCA cicilan 0% mulai Rp500.000. Ajukan sekarang!',
              sender: 'BCA'),
          RejectReason.promotional);
      expect(rejected('Saldo rekening Anda Rp 1.234.567 per 24/12', sender: 'BCA'),
          RejectReason.balanceOnly);
      expect(rejected('Top up Rp100.000 gagal', sender: 'DANA'),
          RejectReason.declined);
    });

    test('every Indonesian bank and e-wallet sender is recognised', () {
      const senders = {
        'BCA': 'BCA',
        'BCAKartuKredit': 'BCA',
        'BRI-INFO': 'BRI',
        'BRImo': 'BRI',
        'BNI-SMS': 'BNI',
        'MANDIRI': 'Bank Mandiri',
        'Livin': 'Livin by Mandiri',
        'BSI': 'BSI',
        'CIMB': 'CIMB Niaga',
        'CIMBNIAGA': 'CIMB Niaga',
        'PERMATA': 'Bank Permata',
        'DANAMON': 'Bank Danamon',
        'BTN': 'BTN',
        'SEABANK': 'SeaBank',
        'JAGO': 'Bank Jago',
        'JENIUS': 'Jenius',
        'BLU': 'blu by BCA Digital',
        'SUPERBANK': 'Superbank',
        'KROM': 'Krom Bank',
        'GoPay': 'GoPay',
        'OVO': 'OVO',
        'DANA': 'DANA',
        'ShopeePay': 'ShopeePay',
        'LinkAja': 'LinkAja',
      };
      senders.forEach((sender, bank) {
        expect(templateForSender(sender)?.bank, bank, reason: sender);
        expect(MessageParser.looksLikeBankSender(sender), isTrue,
            reason: sender);
      });
    });

    test('short codes do not claim unrelated senders', () {
      for (final s in ['LIBRIS', 'BNIAGA', 'BLUE', 'OVOMART', 'AX-SWIGGY-S']) {
        expect(templateForSender(s), isNull, reason: s);
      }
      expect(tracksSender('BRI-INFO', ['BRI']), isTrue);
      expect(tracksSender('LIBRIS', ['BRI']), isFalse);
      expect(templateForSender('JD-HDFCBK-S'), isNull);
    });
  });

  group('Indonesian receipts beat an earlier "pembayaran"', () {
    test('Pembayaran QRIS diterima is income', () {
      final p = ok('Pembayaran QRIS diterima Rp50.000', sender: 'BCA');
      expect(p.amount, Money.fromRupees(50000));
      expect(p.currency, 'IDR');
      expect(p.direction, TxDirection.credit);
    });

    test('other receipt phrases are income', () {
      expect(
          ok('Pembayaran diterima Rp1.250.000 dari BUDI', sender: 'BCA')
              .direction,
          TxDirection.credit);
      final p = ok('Dana diterima Rp1.250.000 dari BUDI', sender: 'DANA');
      expect(p.amount, Money.fromRupees(1250000));
      expect(p.direction, TxDirection.credit);
      expect(
          ok('Anda telah menerima transfer Rp75.000', sender: 'OVO')
              .direction,
          TxDirection.credit);
      final masuk = ok('Pembayaran dari BUDI SANTOSO, uang masuk Rp200.000',
          sender: 'BCA');
      expect(masuk.amount, Money.fromRupees(200000));
      expect(masuk.direction, TxDirection.credit);
    });

    test('the payer side stays an expense', () {
      final qris =
          ok('Pembayaran QRIS berhasil Rp50.000 ke WARUNG ABC', sender: 'BCA');
      expect(qris.amount, Money.fromRupees(50000));
      expect(qris.direction, TxDirection.debit);
      expect(
          ok('Pembayaran Anda sebesar Rp150.000 telah diterima oleh PLN',
                  sender: 'BCA')
              .direction,
          TxDirection.debit);
      expect(
          ok('Pembayaran tagihan Anda sebesar Rp150.000 telah kami terima',
                  sender: 'BCA')
              .direction,
          TxDirection.debit);
      final kepada =
          ok('Pembayaran kepada PLN Rp150.000 telah diterima', sender: 'BCA');
      expect(kepada.amount, Money.fromRupees(150000));
      expect(kepada.direction, TxDirection.debit);
      final merchant =
          ok('Pembayaran ke Merchant X Rp50.000 berhasil', sender: 'BCA');
      expect(merchant.amount, Money.fromRupees(50000));
      expect(merchant.direction, TxDirection.debit);
    });

    test('telah diterima does not override other money-out verbs', () {
      final p = ok('Transfer ke BUDI Rp500.000 telah diterima', sender: 'BCA');
      expect(p.amount, Money.fromRupees(500000));
      expect(p.direction, TxDirection.debit);
      expect(ok('Top up Rp100.000 telah diterima', sender: 'DANA').direction,
          TxDirection.debit);
    });
  });

  test('GoPay outgoing transfer: "udah dikirim ke"', () {
    // Title and body, joined the way `rawMessageFor` does it.
    final p = ok(
      'Transfer berhasil. '
      'Rp1.000 udah dikirim ke SEABANK ADITYA SETYO LUTFIANDHIKA.',
      sender: 'GOPAY',
    );
    expect(p.amount, Money.fromRupees(1000));
    expect(p.currency, 'IDR');
    expect(p.direction, TxDirection.debit);
    expect(p.merchant, 'SEABANK ADITYA SETYO LUTFIANDHIKA');
  });

  group('real transfer notifications', () {
    test('blu credit', () {
      expectNotification(
        package: 'com.bcadigital.blu',
        title: 'Kamu Menerima Dana Nih!',
        text: 'Hore! Ada dana masuk Rp 12.001 dari Aditya Setyo Lutfiandhika',
        rupiah: 12001,
        direction: TxDirection.credit,
        merchant: 'Aditya Setyo Lutfiandhika',
      );
    });

    test('blu debit', () {
      expectNotification(
        package: 'com.bcadigital.blu',
        title: 'Kamu Berhasil Mengirimkan...',
        text: 'Transfer Rp 12.002 ke ADITYA SETYO LUTFIANDHIKA berhasil',
        rupiah: 12002,
        direction: TxDirection.debit,
        merchant: 'ADITYA SETYO LUTFIANDHIKA',
      );
    });

    test('SeaBank credit', () {
      expectNotification(
        package: 'id.co.bankbkemobile.digitalbank',
        title: 'Transfer Masuk',
        text: 'Kamu menerima transfer saldo senilai Rp12.002 ke rekening 4453. Ref. number 20261231NETBIDJA010O0205616625.',
        rupiah: 12002,
        direction: TxDirection.credit,
        accountHint: '4453',
        reference: '20261231NETBIDJA010O0205616625',
      );
    });

    test('SeaBank debit, call centre number ignored', () {
      expectNotification(
        package: 'id.co.bankbkemobile.digitalbank',
        title: 'Realtime Transfer',
        text: 'Kamu baru melakukan transfer real-time senilai Rp12.001 pada 31 Dec 2026 02:31. Jika kamu tidak melakukan ini, segera hubungi 1500130.',
        rupiah: 12001,
        direction: TxDirection.debit,
      );
    });

    test('Aladin credit', () {
      expectNotification(
        package: 'id.aladinbank.mobile',
        title: 'Transaksi Uang Masuk Berhasil',
        text: 'Transaksi transfer masuk sebesar Rp12.002 dari Aditya Setyo Lutfiandhika berhasil',
        rupiah: 12002,
        direction: TxDirection.credit,
        merchant: 'Aditya Setyo Lutfiandhika',
      );
    });

    test('Aladin debit', () {
      expectNotification(
        package: 'id.aladinbank.mobile',
        title: 'Transaksi Uang Keluar Berhasil',
        text: 'Transaksi transfer keluar sebesar Rp12.002 untuk ADITYA SETYO LUTFIANDHIKA berhasil',
        rupiah: 12002,
        direction: TxDirection.debit,
        merchant: 'ADITYA SETYO LUTFIANDHIKA',
      );
    });

    test('Superbank debit, ,00 decimals', () {
      expectNotification(
        package: 'id.co.bankfama.android',
        title: 'Transfer ke Aditya Setyo Lutfiandhika',
        text: 'Transfer sebesar Rp12.001,00 dari Tabungan Utama kamu berhasil.',
        rupiah: 12001,
        direction: TxDirection.debit,
        merchant: 'Aditya Setyo Lutfiandhika',
      );
    });

    test('Jago debit, English', () {
      expectNotification(
        package: 'com.jago.digitalBanking',
        title: 'Jago',
        text: "You've made a transaction of Rp10.000 via GoPay. Need help? Contact Tanya Jago at 1500 746.",
        rupiah: 10000,
        direction: TxDirection.debit,
      );
    });

    test('Jago paid to a merchant', () {
      expectNotification(
        package: 'com.jago.digitalBanking',
        title: 'Jago',
        text: 'You have paid Rp 16.000 to Kedai 1914 BKT BMS. Need help? Contact Tanya Jago at 1500 746.',
        rupiah: 16000,
        direction: TxDirection.debit,
        merchant: 'Kedai 1914 BKT BMS',
      );
    });

    test('GoPay debit', () {
      expectNotification(
        package: 'com.gojek.gopay',
        title: 'Transfer berhasil',
        text: 'Rp10.000 udah dikirim ke SEABANK ADITYA SETYO LUTFIANDHIKA.',
        rupiah: 10000,
        direction: TxDirection.debit,
        merchant: 'SEABANK ADITYA SETYO LUTFIANDHIKA',
      );
    });

    test('Superbank transfer out, payee from the title', () {
      expectNotification(
        package: 'id.co.bankfama.android',
        title: 'Transfer ke Aditya Setyo Lutfiandhika berhasil',
        text: 'Transfer sebesar Rp12.001,00 dari Tabungan Utama kamu berhasil.',
        rupiah: 12001,
        direction: TxDirection.debit,
        merchant: 'Aditya Setyo Lutfiandhika',
      );
    });

    test('Superbank money in, emoji and tap-for-details footer', () {
      expectNotification(
        package: 'id.co.bankfama.android',
        title: 'Asik, ada uang masuk dari ADITYA SETYO LUTFIANDHIKA',
        text: 'Rp12.001,00 udah masuk ke Tabungan Utama kamu. Klik untuk lihat detailnya 🤑',
        rupiah: 12001,
        direction: TxDirection.credit,
        merchant: 'ADITYA SETYO LUTFIANDHIKA',
      );
    });
  });

  group('notification patterns: BCA mobile and myBCA', () {
    test('money in 1: m-Transfer: Dana masuk Rp100.000 dari BUDI SANTOSO', () {
      for (final package in ['com.bca', 'com.bca.mybca.omni.android']) {
        expectNotification(
          package: package,
          title: 'Dana Masuk',
          text: 'm-Transfer: Dana masuk Rp100.000 dari BUDI SANTOSO',
          rupiah: 100000,
          direction: TxDirection.credit,
          merchant: 'BUDI SANTOSO',
        );
      }
    });
    test('money in 2: Uang masuk sebesar Rp 100.000 dari BUDI SANTOSO', () {
      for (final package in ['com.bca', 'com.bca.mybca.omni.android']) {
        expectNotification(
          package: package,
          title: 'Dana Masuk',
          text: 'Uang masuk sebesar Rp 100.000 dari BUDI SANTOSO',
          rupiah: 100000,
          direction: TxDirection.credit,
          merchant: 'BUDI SANTOSO',
        );
      }
    });
    test('money out 3: m-Transfer: Rp100.000,00 ke SITI AMINAH berhasil', () {
      for (final package in ['com.bca', 'com.bca.mybca.omni.android']) {
        expectNotification(
          package: package,
          title: 'Transfer Berhasil',
          text: 'm-Transfer: Rp100.000,00 ke SITI AMINAH berhasil',
          rupiah: 100000,
          direction: TxDirection.debit,
          merchant: 'SITI AMINAH',
        );
      }
    });
    test('money out 4: Pembayaran QRIS sebesar Rp50.000 di TOKO MAJU berhasil', () {
      for (final package in ['com.bca', 'com.bca.mybca.omni.android']) {
        expectNotification(
          package: package,
          title: 'Transfer Berhasil',
          text: 'Pembayaran QRIS sebesar Rp50.000 di TOKO MAJU berhasil',
          rupiah: 50000,
          direction: TxDirection.debit,
          merchant: 'TOKO MAJU',
        );
      }
    });
  });

  group('notification patterns: wondr by BNI and BNI Mobile', () {
    test('money in 1: Kamu menerima transfer sebesar Rp100.000 dari BUDI SANTOSO', () {
      for (final package in ['id.bni.wondr', 'src.com.bni']) {
        expectNotification(
          package: package,
          title: 'Dana Masuk',
          text: 'Kamu menerima transfer sebesar Rp100.000 dari BUDI SANTOSO',
          rupiah: 100000,
          direction: TxDirection.credit,
          merchant: 'BUDI SANTOSO',
        );
      }
    });
    test('money in 2: Uang masuk Rp 100.000', () {
      for (final package in ['id.bni.wondr', 'src.com.bni']) {
        expectNotification(
          package: package,
          title: 'Dana Masuk',
          text: 'Uang masuk Rp 100.000',
          rupiah: 100000,
          direction: TxDirection.credit,
        );
      }
    });
    test('money out 3: Transfer sebesar Rp100.000,00 ke SITI AMINAH berhasil', () {
      for (final package in ['id.bni.wondr', 'src.com.bni']) {
        expectNotification(
          package: package,
          title: 'Transfer Berhasil',
          text: 'Transfer sebesar Rp100.000,00 ke SITI AMINAH berhasil',
          rupiah: 100000,
          direction: TxDirection.debit,
          merchant: 'SITI AMINAH',
        );
      }
    });
    test('money out 4: Transaksi QRIS sebesar Rp50.000 di TOKO MAJU berhasil', () {
      for (final package in ['id.bni.wondr', 'src.com.bni']) {
        expectNotification(
          package: package,
          title: 'Transfer Berhasil',
          text: 'Transaksi QRIS sebesar Rp50.000 di TOKO MAJU berhasil',
          rupiah: 50000,
          direction: TxDirection.debit,
          merchant: 'TOKO MAJU',
        );
      }
    });
  });

  group("notification patterns: Livin' by Mandiri", () {
    test('money in 1: Rekening Anda telah dikreditkan sebesar Rp 100.000 dari BUDI SANTOSO', () {
      expectNotification(
        package: 'id.bmri.livin',
        title: 'Dana Masuk',
        text: 'Rekening Anda telah dikreditkan sebesar Rp 100.000 dari BUDI SANTOSO',
        rupiah: 100000,
        direction: TxDirection.credit,
        merchant: 'BUDI SANTOSO',
      );
    });
    test('money out 2: Transfer Rp 100.000 ke SITI AMINAH berhasil', () {
      expectNotification(
        package: 'id.bmri.livin',
        title: 'Transaksi Berhasil',
        text: 'Transfer Rp 100.000 ke SITI AMINAH berhasil',
        rupiah: 100000,
        direction: TxDirection.debit,
        merchant: 'SITI AMINAH',
      );
    });
    test('money out 3: Pembayaran QRIS Rp 50.000 di TOKO MAJU berhasil', () {
      expectNotification(
        package: 'id.bmri.livin',
        title: 'Transaksi Berhasil',
        text: 'Pembayaran QRIS Rp 50.000 di TOKO MAJU berhasil',
        rupiah: 50000,
        direction: TxDirection.debit,
        merchant: 'TOKO MAJU',
      );
    });
  });

  group('notification patterns: BRImo', () {
    test('money in 1: Dana masuk Rp100.000 ke rekening Anda', () {
      expectNotification(
        package: 'id.co.bri.brimo',
        title: 'Dana Masuk',
        text: 'Dana masuk Rp100.000 ke rekening Anda',
        rupiah: 100000,
        direction: TxDirection.credit,
      );
    });
    test('money in 2: Transfer dari BUDI SANTOSO sebesar Rp100.000 berhasil diterima', () {
      expectNotification(
        package: 'id.co.bri.brimo',
        title: 'Dana Masuk',
        text: 'Transfer dari BUDI SANTOSO sebesar Rp100.000 berhasil diterima',
        rupiah: 100000,
        direction: TxDirection.credit,
        merchant: 'BUDI SANTOSO',
      );
    });
    test('money out 3: Transfer sebesar Rp100.000 ke SITI AMINAH berhasil', () {
      expectNotification(
        package: 'id.co.bri.brimo',
        title: 'Transaksi Berhasil',
        text: 'Transfer sebesar Rp100.000 ke SITI AMINAH berhasil',
        rupiah: 100000,
        direction: TxDirection.debit,
        merchant: 'SITI AMINAH',
      );
    });
    test('money out 4: Pembayaran QRIS Rp50.000 ke TOKO MAJU berhasil', () {
      expectNotification(
        package: 'id.co.bri.brimo',
        title: 'Transaksi Berhasil',
        text: 'Pembayaran QRIS Rp50.000 ke TOKO MAJU berhasil',
        rupiah: 50000,
        direction: TxDirection.debit,
        merchant: 'TOKO MAJU',
      );
    });
  });

  group('notification patterns: DANA', () {
    test('money in 1: Kamu menerima Rp100.000 dari BUDI SANTOSO', () {
      expectNotification(
        package: 'id.dana',
        title: 'Dana Masuk!',
        text: 'Kamu menerima Rp100.000 dari BUDI SANTOSO',
        rupiah: 100000,
        direction: TxDirection.credit,
        merchant: 'BUDI SANTOSO',
      );
    });
    test('money in 2: Top up Rp100.000 berhasil', () {
      expectNotification(
        package: 'id.dana',
        title: 'Dana Masuk!',
        text: 'Top up Rp100.000 berhasil',
        rupiah: 100000,
        direction: TxDirection.credit,
      );
    });
    test('money out 3: Kamu baru saja membayar Rp50.000 di TOKO MAJU', () {
      expectNotification(
        package: 'id.dana',
        title: 'Transaksi Berhasil',
        text: 'Kamu baru saja membayar Rp50.000 di TOKO MAJU',
        rupiah: 50000,
        direction: TxDirection.debit,
        merchant: 'TOKO MAJU',
      );
    });
    test('money out 4: Kirim uang Rp100.000 ke SITI AMINAH berhasil', () {
      expectNotification(
        package: 'id.dana',
        title: 'Transaksi Berhasil',
        text: 'Kirim uang Rp100.000 ke SITI AMINAH berhasil',
        rupiah: 100000,
        direction: TxDirection.debit,
        merchant: 'SITI AMINAH',
      );
    });
  });

  group('notification patterns: OVO', () {
    test('money in 1: Kamu menerima transfer Rp100.000 dari BUDI SANTOSO', () {
      expectNotification(
        package: 'ovo.id',
        title: 'Transfer Masuk',
        text: 'Kamu menerima transfer Rp100.000 dari BUDI SANTOSO',
        rupiah: 100000,
        direction: TxDirection.credit,
        merchant: 'BUDI SANTOSO',
      );
    });
    test('money in 2: OVO Cash kamu bertambah Rp100.000', () {
      expectNotification(
        package: 'ovo.id',
        title: 'Transfer Masuk',
        text: 'OVO Cash kamu bertambah Rp100.000',
        rupiah: 100000,
        direction: TxDirection.credit,
      );
    });
    test('money out 3: Kamu baru saja bayar Rp50.000 di TOKO MAJU', () {
      expectNotification(
        package: 'ovo.id',
        title: 'Pembayaran Berhasil',
        text: 'Kamu baru saja bayar Rp50.000 di TOKO MAJU',
        rupiah: 50000,
        direction: TxDirection.debit,
        merchant: 'TOKO MAJU',
      );
    });
    test('money out 4: Transfer Rp100.000 ke SITI AMINAH berhasil', () {
      expectNotification(
        package: 'ovo.id',
        title: 'Pembayaran Berhasil',
        text: 'Transfer Rp100.000 ke SITI AMINAH berhasil',
        rupiah: 100000,
        direction: TxDirection.debit,
        merchant: 'SITI AMINAH',
      );
    });
  });

  group('notification patterns: ShopeePay', () {
    test('money in 1: Kamu menerima transfer sebesar Rp100.000 dari BUDI SANTOSO', () {
      for (final package in ['com.shopee.id', 'com.shopeepay.id']) {
        expectNotification(
          package: package,
          title: 'Dana Masuk',
          text: 'Kamu menerima transfer sebesar Rp100.000 dari BUDI SANTOSO',
          rupiah: 100000,
          direction: TxDirection.credit,
          merchant: 'BUDI SANTOSO',
        );
      }
    });
    test('money in 2: Saldo ShopeePay kamu bertambah Rp100.000', () {
      for (final package in ['com.shopee.id', 'com.shopeepay.id']) {
        expectNotification(
          package: package,
          title: 'Dana Masuk',
          text: 'Saldo ShopeePay kamu bertambah Rp100.000',
          rupiah: 100000,
          direction: TxDirection.credit,
        );
      }
    });
    test('money out 3: Pembayaran sebesar Rp50.000 di TOKO MAJU berhasil', () {
      for (final package in ['com.shopee.id', 'com.shopeepay.id']) {
        expectNotification(
          package: package,
          title: 'Pembayaran Berhasil',
          text: 'Pembayaran sebesar Rp50.000 di TOKO MAJU berhasil',
          rupiah: 50000,
          direction: TxDirection.debit,
          merchant: 'TOKO MAJU',
        );
      }
    });
    test('money out 4: Transfer Rp100.000 ke SITI AMINAH berhasil', () {
      for (final package in ['com.shopee.id', 'com.shopeepay.id']) {
        expectNotification(
          package: package,
          title: 'Pembayaran Berhasil',
          text: 'Transfer Rp100.000 ke SITI AMINAH berhasil',
          rupiah: 100000,
          direction: TxDirection.debit,
          merchant: 'SITI AMINAH',
        );
      }
    });
  });

  group('notification patterns: LinkAja', () {
    test('money in 1: Saldo kamu bertambah sebesar Rp100.000 dari BUDI SANTOSO', () {
      expectNotification(
        package: 'com.telkom.mwallet',
        title: 'Dana Masuk',
        text: 'Saldo kamu bertambah sebesar Rp100.000 dari BUDI SANTOSO',
        rupiah: 100000,
        direction: TxDirection.credit,
        merchant: 'BUDI SANTOSO',
      );
    });
    test('money in 2: Kamu menerima Rp100.000', () {
      expectNotification(
        package: 'com.telkom.mwallet',
        title: 'Dana Masuk',
        text: 'Kamu menerima Rp100.000',
        rupiah: 100000,
        direction: TxDirection.credit,
      );
    });
    test('money out 3: Pembayaran sebesar Rp50.000 ke TOKO MAJU berhasil', () {
      expectNotification(
        package: 'com.telkom.mwallet',
        title: 'Transaksi Berhasil',
        text: 'Pembayaran sebesar Rp50.000 ke TOKO MAJU berhasil',
        rupiah: 50000,
        direction: TxDirection.debit,
        merchant: 'TOKO MAJU',
      );
    });
    test('money out 4: Kirim uang Rp100.000 ke SITI AMINAH berhasil', () {
      expectNotification(
        package: 'com.telkom.mwallet',
        title: 'Transaksi Berhasil',
        text: 'Kirim uang Rp100.000 ke SITI AMINAH berhasil',
        rupiah: 100000,
        direction: TxDirection.debit,
        merchant: 'SITI AMINAH',
      );
    });
  });

  group('notification patterns: Bank Jago, money in', () {
    test("money in 1: You've received Rp 100.000 from BUDI SANTOSO.", () {
      expectNotification(
        package: 'com.jago.digitalBanking',
        title: 'Jago',
        text: "You've received Rp 100.000 from BUDI SANTOSO.",
        rupiah: 100000,
        direction: TxDirection.credit,
        merchant: 'BUDI SANTOSO',
      );
    });
    test('money in 2: Money in: Rp 100.000', () {
      expectNotification(
        package: 'com.jago.digitalBanking',
        title: 'Jago',
        text: 'Money in: Rp 100.000',
        rupiah: 100000,
        direction: TxDirection.credit,
      );
    });
    test('money in 3: Kamu menerima Rp 100.000 dari BUDI SANTOSO', () {
      expectNotification(
        package: 'com.jago.digitalBanking',
        title: 'Jago',
        text: 'Kamu menerima Rp 100.000 dari BUDI SANTOSO',
        rupiah: 100000,
        direction: TxDirection.credit,
        merchant: 'BUDI SANTOSO',
      );
    });
  });

  group('notification patterns: GoPay and Gojek, money in', () {
    test('money in 1: Rp100.000 udah masuk ke GoPay kamu dari BUDI SANTOSO', () {
      for (final package in ['com.gojek.gopay', 'com.gojek.app']) {
        expectNotification(
          package: package,
          title: 'Transfer masuk',
          text: 'Rp100.000 udah masuk ke GoPay kamu dari BUDI SANTOSO',
          rupiah: 100000,
          direction: TxDirection.credit,
          merchant: 'BUDI SANTOSO',
        );
      }
    });
    test('money in 2: Kamu nerima Rp100.000 dari BUDI SANTOSO', () {
      for (final package in ['com.gojek.gopay', 'com.gojek.app']) {
        expectNotification(
          package: package,
          title: 'Transfer masuk',
          text: 'Kamu nerima Rp100.000 dari BUDI SANTOSO',
          rupiah: 100000,
          direction: TxDirection.credit,
          merchant: 'BUDI SANTOSO',
        );
      }
    });
  });

  group('notification patterns: wording without a helpful title', () {
    test('money in 1: Kamu nerima Rp100.000 dari BUDI SANTOSO 🎉 Klik untuk lihat detailnya', () {
      expectNotification(
        package: 'com.gojek.gopay',
        title: 'GoPay',
        text: 'Kamu nerima Rp100.000 dari BUDI SANTOSO 🎉 Klik untuk lihat detailnya',
        rupiah: 100000,
        direction: TxDirection.credit,
        merchant: 'BUDI SANTOSO',
      );
    });
    test('money in 2: OVO Cash kamu bertambah Rp100.000,00', () {
      expectNotification(
        package: 'ovo.id',
        title: 'OVO',
        text: 'OVO Cash kamu bertambah Rp100.000,00',
        rupiah: 100000,
        direction: TxDirection.credit,
      );
    });
    test('money in 3: Saldo kamu bertambah Rp 100.000', () {
      expectNotification(
        package: 'com.telkom.mwallet',
        title: 'LinkAja',
        text: 'Saldo kamu bertambah Rp 100.000',
        rupiah: 100000,
        direction: TxDirection.credit,
      );
    });
    test('money out 4: Rp100.000 ke SITI AMINAH berhasil', () {
      expectNotification(
        package: 'com.bca',
        title: 'BCA',
        text: 'Rp100.000 ke SITI AMINAH berhasil',
        rupiah: 100000,
        direction: TxDirection.debit,
        merchant: 'SITI AMINAH',
      );
    });
    test('money out 5: Kamu baru saja membayar Rp50.000 di TOKO MAJU. Cek detailnya di aplikasi.', () {
      expectNotification(
        package: 'id.dana',
        title: 'DANA',
        text: 'Kamu baru saja membayar Rp50.000 di TOKO MAJU. Cek detailnya di aplikasi.',
        rupiah: 50000,
        direction: TxDirection.debit,
        merchant: 'TOKO MAJU',
      );
    });
  });

  group('notification patterns: IN wording that looks like OUT', () {
    test('money in to the own pocket, berhasil', () {
      expectNotification(
        package: 'id.co.bankfama.android',
        title: 'Superbank',
        text: 'Uang masuk Rp100.000 ke Tabungan Utama kamu berhasil',
        rupiah: 100000,
        direction: TxDirection.credit,
      );
    });
    test('QRIS payment received', () {
      expectNotification(
        package: 'com.bca',
        title: 'BCA',
        text: 'Transaksi QRIS sebesar Rp50.000 diterima',
        rupiah: 50000,
        direction: TxDirection.credit,
      );
    });
  });
}
