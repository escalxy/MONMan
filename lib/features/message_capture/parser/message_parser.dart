import '../../../core/money.dart';
import '../../../data/tables.dart';
import 'bank_message.dart';
import 'bank_templates.dart';

/// Parses bank and e-wallet SMS/notifications on-device. Nothing leaves the phone.
///
/// Deliberately conservative: when in doubt it returns a low confidence (so the
/// card waits in the inbox) or rejects outright. A false *reject* costs one
/// manual entry. A false *accept* silently corrupts the ledger.
class MessageParser {
  const MessageParser();

  // ── Noise ────────────────────────────────────────────────────────────────

  static final _otp = RegExp(
    r'\b(otp|one[\s-]?time[\s-]?password|verification code|do not share|'
    r'kode\s+verifikasi|jangan\s+(?:bagikan|beritahukan|berikan)|rahasiakan)\b',
    caseSensitive: false,
  );

  /// A transaction that never happened. Booking these invents spending.
  static final _declined = RegExp(
    r'\b(declined|failed|unsuccessful|not processed|could not be|rejected|reversal failed|'
    r'gagal|ditolak|tidak\s+berhasil)\b',
    caseSensitive: false,
  );

  static final _promotional = RegExp(
    r'\b(offer|cashback offer|sale|win |congratulations|click here|apply now|'
    r'lowest price|discount|loan offer|pre-?approved|t&c apply|unsubscribe|'
    r'promo|diskon|penawaran|ajukan sekarang)\b',
    caseSensitive: false,
  );

  // ── Direction ────────────────────────────────────────────────────────────

  /// Money out. `Sent Rs.232.00 From <bank> A/C *1234` is a real UPI debit
  /// format (GitHub #165), so a bare "sent" counts.
  static final _debit = RegExp(
    r'\b(debited|debit|spent|withdrawn|withdrawal|paid|purchase|'
    r'deducted|transferred to|sent\b|dr\b|made\s+a\s+transaction)',
    caseSensitive: false,
  );

  /// Money in. Refunds and reversals are credits, not expenses.
  static final _credit = RegExp(
    r'\b(credited|credit|received|deposited|refund(ed)?|reversed|'
    r'added to|money\s+in(?=\s*(?::|rp\b))|cr\b)',
    caseSensitive: false,
  );

  /// Indonesian money-out words (whole words/phrases). Generic `debit` is
  /// already covered by [_debit].
  static final _idDebit = RegExp(
    r'\b(?:pembayaran(?:\s+berhasil)?|transfer\s+keluar|transfer\s+ke|didebet|'
    r'pembelian|tarik\s+tunai|membayar|bayar|belanja|terpotong|dipotong|'
    r'top\s?up|penarikan|pengeluaran|kirim\s+uang|'
    // `udah/sudah dikirim ke BUDI` (GoPay). Money sent to the user (`ke
    // kamu`, `ke rekening Anda`) is not money out.
    r'dikirim\s+ke(?!\s+(?:(?:rekening|rek|akun|saldo|dompet)\s+)?'
    r'(?:kamu|anda)\b|\s+e-?mail\b)|'
    // The user as the sender: `Kamu Berhasil Mengirimkan`, `Kamu baru
    // melakukan transfer`. `BUDI mengirim Rp5.000 ke kamu` doesn't match.
    r'(?:kamu|anda)\s+(?:(?:baru|saja|telah|sudah|berhasil)\s+)*'
    r'(?:mengirim(?:kan)?|melakukan\s+transfer)|'
    // An outgoing QRIS payment, unless it reports money received.
    r'transaksi\s+qris(?![^!?]*\bditerima)|'
    // `Rp100.000 ke BUDI berhasil`. A destination of the user's own
    // (`ke GoPay kamu`) is money in, not out.
    r'(?:rp\.?|idr)\s*\d[\d.,]*\s+ke(?!\s+(?:\w+\s+){0,2}(?:kamu|anda)\b)'
    r'(?=\s[^!?]{2,60}?\bberhasil))\b',
    caseSensitive: false,
  );

  /// Indonesian money-in words. Bare `masuk` is deliberately not here, see
  /// [_idWeakCredit].
  static final _idCredit = RegExp(
    r'\b(?:transfer\s+masuk|dana\s+masuk|dikredit|kredit|diterima|menerima|'
    r'setor\s+tunai|setoran|cashback|terima\s+uang|pemasukan|nerima|'
    r'uang\s+masuk|(?:saldo|cash)(?:\s+\w+){0,2}\s+bertambah)\b',
    caseSensitive: false,
  );

  /// Fund-receipt phrases. These decide credit even when `pembayaran` comes
  /// first, so a merchant's `Pembayaran QRIS diterima Rp50.000` is income.
  /// `qris diterima` also covers `pembayaran qris diterima`.
  static final _idReceipt = RegExp(
    r'\b(?:qris\s+diterima|pembayaran\s+diterima|telah\s+diterima|'
    r'dana\s+diterima|uang\s+masuk|transfer\s+masuk|'
    r'anda\s+(?:telah\s+)?menerima)\b',
    caseSensitive: false,
  );

  /// The payer's own receipt: the biller received the user's money, e.g.
  /// `Pembayaran Anda telah diterima oleh PLN`. When any of these appear,
  /// [_idReceipt] gets no priority and the first-verb rule decides as before.
  static final _idPayerSide = RegExp(
    r'\b(?:diterima\s+oleh|kami\s+terima|'
    r'pembayaran\s+(?:anda|ke(?:pada)?|tagihan)|'
    r'(?:berhasil|telah)\s+dibayar)\b',
    caseSensitive: false,
  );

  /// The one debit word a receipt phrase may override, see [_receiptWins].
  static final _idPaymentWord = RegExp(r'\bpembayaran\b', caseSensitive: false);

  /// A bare `masuk` ("saldo ... masuk") only counts when nothing more specific
  /// was found, because it also appears in unrelated phrases.
  static final _idWeakCredit = RegExp(r'\bmasuk\b', caseSensitive: false);

  /// `kartu kredit` / `kartu debit` name a product, not a direction.
  static final _cardProduct = RegExp(
    r'\bkartu\s+(?:kredit|debit)\b',
    caseSensitive: false,
  );

  /// Emoji (`… detailnya 🤑`), which would otherwise end a name unreadably.
  static final _emoji = RegExp(
    r'[\p{Extended_Pictographic}\u{1F3FB}-\u{1F3FF}\u{FE0F}\u{200D}]',
    unicode: true,
  );

  /// The user's own default pocket (Superbank), never the counterparty.
  static final _ownPocket = RegExp(
    r'^tabungan\s+utama\b',
    caseSensitive: false,
  );

  /// Help, security and "tap for details" footers (`Need help? Contact … at 1500 746`, `Jika
  /// kamu tidak melakukan ini, … hubungi 1500130`). Their phone numbers must
  /// never be read as a payee, account or amount.
  static final _supportFooter = RegExp(
    r'\b(?:need\s+help\?|jika\s+(?:kamu|anda)\s+(?:tidak|tdk)\s+'
    r'(?:merasa\s+)?melakukan|klik\s+untuk\s+(?:lihat|melihat|cek))[\s\S]*$',
    caseSensitive: false,
  );

  // ── Fields ───────────────────────────────────────────────────────────────

  /// The digits of an amount with any `.`/`,` separators; see [_parseNumber].
  static const _num = r'([0-9]+(?:[.,][0-9]+)*)';

  /// `Rp50.000`, `Rp. 1.250.000`, `IDR 250000`, plus the legacy `Rs.500`,
  /// `INR 1234.00`, `₹1,000`. Group 1 is Rp/IDR, group 2 Rs/INR/₹, group 3
  /// the number.
  static final _amount = RegExp(
    r'(?:(?<![a-z])(rp\.?|idr)|(rs\.?|inr|₹))\s*' + _num,
    caseSensitive: false,
  );

  /// `A/c XX1234`, `A/C no. XXXX1234`, `ac ***1234`, `Card ending 5678`.
  static final _accountHint = RegExp(
    r'(?:a/?c(?:count)?(?:\s*no\.?)?|card(?:\s*(?:no\.?|ending|xx))?|'
    r'\brek(?:ening)?(?:\s*no\.?)?)'
    r'[\s:.]*[xX*\d]*?(\d{4})\b',
    caseSensitive: false,
  );

  /// `Avl Bal Rs.5000`, `Available Balance: INR 5,000.00`,
  /// `BAL-Rs.1050.95` (GitHub #211).
  static final _availableBalance = RegExp(
    r'(?:avl\.?\s*bal|available\s*balance|a/?c\s*bal|bal(?:ance)?|(?<!\btransfer\s)saldo(?!(?:\s+\w+){0,2}\s+bertambah\b))'
    r'[\s:.\-a-z]*?(?:(?<![a-z])(?:rp\.?|idr)|rs\.?|inr|₹)\s*'
    '$_num',
    caseSensitive: false,
  );

  /// `Ref no 9988…`, `UTR 1234…`, `(UPI 123456789012)` (GitHub #165).
  static final _reference = RegExp(
    r'(?:ref(?:erence)?(?:[\s.]*(?:number|num|no|id)\b)?|txn(?:\s*id)?|utr|\(upi)'
    // At least one digit, so a label word is never taken as the reference.
    r'[\s.:#no]*((?=[A-Za-z]*\d)[A-Za-z0-9]{6,40})',
    caseSensitive: false,
  );

  static const _idName = r'([A-Za-z][A-Za-z0-9 &._-]{2,40}?)'
      r'(?:\s+(?:pada|tgl|tanggal|berhasil|dengan|ref|saldo|sisa|ke|via|no|jam|'
      r'pukul|di|sebesar|senilai|sejumlah)\b|'
      r'[.,;*]|\s*$)';

  /// Merchant / counterparty. Ordered: most specific pattern first.
  static final _merchantPatterns = <RegExp>[
    RegExp(r'\bVPA\s+([a-zA-Z0-9._-]+@[a-zA-Z]+)', caseSensitive: false),
    // `Rs 1158 spent@ WWW AMAZON on 14OCT26` (a card SMS, #211).
    RegExp(r'\bspent\s*@\s*([A-Za-z0-9 &._-]{3,40}?)\s+on\b',
        caseSensitive: false),
    RegExp(r'\btrf\s+to\s+([A-Za-z0-9 &._-]{3,40})', caseSensitive: false),
    RegExp(r'\b(?:to|at)\s+([A-Z][A-Za-z0-9 &._-]{2,40}?)\s+on\b'),
    RegExp(r'\bat\s+([A-Za-z0-9 &._-]{3,40}?)(?:\s+on|\.|,|$)',
        caseSensitive: false),
    RegExp(r'\bto\s+([A-Za-z0-9 &._-]{3,40}?)(?:\s+on|\.|,|$)',
        caseSensitive: false),
    // `received Rp 100.000 from BUDI` (Bank Jago).
    RegExp('\\breceived\\s+(?:rp\\.?|idr)\\s*[\\d.,]+\\s+from\\s+$_idName',
        caseSensitive: false),
    // Indonesian: `di INDOMARET berhasil`, `kepada BUDI`, `dari BUDI SANTOSO`,
    // `ke GOPAY`. `ke rek 123…` is an account and `ke GoPay kamu` is the
    // user's own, not a name.
    RegExp(
        '\\b(?:di|kepada|dari|'
        'ke(?!\\s+(?:rek|(?:\\w+\\s+){0,2}(?:kamu|anda)\\b)))\\s+$_idName',
        caseSensitive: false),
    // `Rp12.002 untuk BUDI SANTOSO` (Aladin). Only right after the amount,
    // and not `untuk pembayaran …`, which names a purpose.
    RegExp(
        r'\b(?:rp\.?|idr)\s*[\d.,]+\s+untuk\s+'
        r'(?!(?:pembayaran|pembelian|tagihan|transaksi)\b)'
        '$_idName',
        caseSensitive: false),
    RegExp(r'\binfo[:\s]+([A-Za-z0-9 &._*-]{3,40})', caseSensitive: false),
  ];

  // ── Entry point ──────────────────────────────────────────────────────────

  ParseResult parse(RawMessage msg) {
    if (_otp.hasMatch(msg.body)) return const Rejected(RejectReason.otp);
    if (_declined.hasMatch(msg.body)) {
      return const Rejected(RejectReason.declined);
    }
    final body = msg.body
        .replaceAll(_emoji, '')
        .replaceFirst(_supportFooter, '');

    final found = _extractAmount(body);
    final amount = found?.amount;
    if (amount == null) {
      // The only figure present was a balance ("Your A/c bal is Rs.5,000") —
      // `_extractAmount` deliberately skips it, so say so precisely.
      if (_availableBalance.hasMatch(body)) {
        return const Rejected(RejectReason.balanceOnly);
      }
      // No amount at all → promotional chatter, not a transaction.
      return _promotional.hasMatch(body)
          ? const Rejected(RejectReason.promotional)
          : const Rejected(RejectReason.noAmount);
    }

    final direction = _extractDirection(body);
    if (direction == null) {
      // Has an amount but no debit/credit verb: almost always a balance
      // enquiry ("Your A/c bal is Rs.500") or an advert.
      if (_availableBalance.hasMatch(body)) {
        return const Rejected(RejectReason.balanceOnly);
      }
      return _promotional.hasMatch(body)
          ? const Rejected(RejectReason.promotional)
          : const Rejected(RejectReason.noDirection);
    }

    // A promo can still quote an amount ("spend Rs.500, get cashback").
    // Only reject when it has no account hint — a real txn always names one.
    final hint = _accountHintOf(body);
    if (_promotional.hasMatch(body) && hint == null) {
      return const Rejected(RejectReason.promotional);
    }

    final merchant = _extractMerchant(body);
    final reference = _match(_reference, body);
    final balance = _extractBalance(body);

    return ParsedMessage(
      amount: amount,
      currency: found!.currency,
      direction: direction,
      accountHint: hint,
      merchant: merchant,
      reference: reference,
      availableBalance: balance,
      confidence: _score(
        hasHint: hint != null,
        hasMerchant: merchant != null,
        hasRef: reference != null,
        hasBalance: balance != null,
        senderLooksLikeBank: looksLikeBankSender(msg.sender),
      ),
    );
  }

  // ── Helpers ──────────────────────────────────────────────────────────────

  /// Prefixed bank sender IDs look like `AD-BANKXX`, `VM-BANKXX`,
  /// `AX-BANKXX-S` — two letters, a dash, an alphabetic short code, and
  /// often a `-S`/`-T`/`-G`/`-P` suffix. Never a phone number.
  static bool looksLikeBankSender(String sender) {
    final s = sender.trim().toUpperCase();
    if (RegExp(r'^\+?\d{6,}$').hasMatch(s)) return false; // a person
    return RegExp(r'^[A-Z]{2}-[A-Z0-9]{4,10}(?:-[STPG])?$').hasMatch(s) ||
        RegExp(r'^[A-Z]{4,12}$').hasMatch(s) ||
        // Known Indonesian senders: `BCA`, `BRI-INFO`, `BCAKartuKredit`.
        templateForSender(s) != null;
  }

  /// Turns `50.000`, `150.000,00`, `1,500,000.00`, `250000` or `500.00` into
  /// money. Separators are told apart by shape: a lone separator followed by
  /// exactly 3 digits is thousands (`50.000`, `1,500`); one followed by 1-2
  /// digits is decimals (`500.00`, `12,5`); repeated separators are thousands;
  /// with both kinds present the last one is the decimal mark.
  static Money? _parseNumber(String raw) {
    final seps = [for (final m in RegExp(r'[.,]').allMatches(raw)) m.group(0)!];
    if (seps.isEmpty) return Money.tryParse(raw);
    final last = raw.lastIndexOf('.') > raw.lastIndexOf(',')
        ? raw.lastIndexOf('.')
        : raw.lastIndexOf(',');
    final tail = raw.substring(last + 1);
    final head = raw.substring(0, last).replaceAll(RegExp(r'[.,]'), '');
    final mixed = seps.contains('.') && seps.contains(',');
    final bool decimal;
    if (mixed) {
      decimal = tail.length <= 2;
    } else if (seps.length > 1) {
      decimal = false;
    } else {
      decimal = tail.length != 3 || head == '0';
    }
    return Money.tryParse(decimal ? '$head.$tail' : '$head$tail');
  }

  ({Money amount, String currency})? _extractAmount(String body) {
    // Prefer the amount *not* attached to a balance phrase.
    final balanceMatch = _availableBalance.firstMatch(body);
    for (final m in _amount.allMatches(body)) {
      if (balanceMatch != null &&
          m.start >= balanceMatch.start &&
          m.end <= balanceMatch.end) {
        continue; // that's the balance, not the txn amount
      }
      final parsed = _parseNumber(m.group(3)!);
      if (parsed != null && parsed.isPositive) {
        return (
          amount: parsed,
          currency: m.group(1) != null ? 'IDR' : 'INR',
        );
      }
    }
    return null;
  }

  Money? _extractBalance(String body) {
    final m = _availableBalance.firstMatch(body);
    if (m == null) return null;
    return _parseNumber(m.group(1)!);
  }

  /// Whichever verb appears first wins. "Rs.100 debited ... Avl Bal credited"
  /// style messages are debits.
  ///
  /// Specific phrases (`transfer masuk`, `top up`) beat the bare word `masuk`,
  /// which only decides when nothing else matched. `kartu kredit/debit` is
  /// blanked out first: it names a card, not a direction.
  ///
  /// One exception runs first, see [_receiptWins].
  TxDirection? _extractDirection(String raw) {
    final body = raw.replaceAllMapped(
      _cardProduct,
      (m) => ' ' * m.group(0)!.length,
    );
    if (_receiptWins(body)) return TxDirection.credit;
    final d = _firstStart(body, _debit, _idDebit);
    final c = _firstStart(body, _credit, _idCredit);
    if (d == null && c == null) {
      return _idWeakCredit.hasMatch(body) ? TxDirection.credit : null;
    }
    if (d == null) return TxDirection.credit;
    if (c == null) return TxDirection.debit;
    return d < c ? TxDirection.debit : TxDirection.credit;
  }

  /// A fund-receipt phrase ([_idReceipt]) means credit even after an earlier
  /// `pembayaran`, as in `Pembayaran QRIS diterima Rp50.000`.
  ///
  /// `telah diterima` is ambiguous, so the priority is switched off in two
  /// cases and the first-verb rule decides as before (never a forced debit):
  /// the text is the payer's own receipt ([_idPayerSide]), or it has any
  /// other money-out word (`transfer ke`, `top up`, `debited`, ...), as in
  /// `Transfer ke BUDI Rp500.000 telah diterima`.
  static bool _receiptWins(String body) {
    if (!_idReceipt.hasMatch(body) || _idPayerSide.hasMatch(body)) {
      return false;
    }
    final rest = body.replaceAll(_idPaymentWord, ' ');
    return !_debit.hasMatch(rest) && !_idDebit.hasMatch(rest);
  }

  static int? _firstStart(String body, RegExp a, RegExp b) {
    final x = a.firstMatch(body)?.start;
    final y = b.firstMatch(body)?.start;
    if (x == null) return y;
    if (y == null) return x;
    return x < y ? x : y;
  }

  String? _accountHintOf(String body) => _match(_accountHint, body);

  String? _extractMerchant(String body) {
    for (final p in _merchantPatterns) {
      final m = p.firstMatch(body);
      final raw = m?.group(1)?.trim();
      if (raw == null || raw.isEmpty) continue;
      final cleaned = raw.replaceAll(RegExp(r'[.,;]+$'), '').trim();
      // Reject things that are obviously not a name.
      if (cleaned.length < 3) continue;
      if (_ownPocket.hasMatch(cleaned)) continue;
      if (RegExp(r'^\d+$').hasMatch(cleaned)) continue;
      if (RegExp(r'^(your|the|a/?c|account)$', caseSensitive: false)
          .hasMatch(cleaned)) {
        continue;
      }
      return cleaned;
    }
    return null;
  }

  static String? _match(RegExp re, String body) {
    final m = re.firstMatch(body);
    final g = m?.group(1)?.trim();
    return (g == null || g.isEmpty) ? null : g;
  }

  /// Confidence rewards corroborating evidence. Amount + direction alone is
  /// only 40 — never enough to auto-post.
  int _score({
    required bool hasHint,
    required bool hasMerchant,
    required bool hasRef,
    required bool hasBalance,
    required bool senderLooksLikeBank,
  }) {
    var score = 40; // we have an amount and a direction
    if (senderLooksLikeBank) score += 20;
    if (hasHint) score += 20;
    if (hasRef) score += 10;
    if (hasBalance) score += 5;
    if (hasMerchant) score += 5;
    return score.clamp(0, 100);
  }
}

// The banks MONMan knows, and their sender codes: bank_templates.dart.
