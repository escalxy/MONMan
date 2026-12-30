import '../../data/tables.dart';
import 'notification_bridge.dart';
import 'parser/bank_message.dart';

/// The sender name each built-in app's captures carry, keyed like
/// `NotificationFilter.DEFAULT_PACKAGES` in BankNotificationListenerService.kt.
/// The parser scores a known bank sender higher, and the review card shows it.
const kNotificationSenders = <String, String>{
  'src.com.bni': 'BNI',
  'id.bni.wondr': 'BNI',
  'com.jago.digitalBanking': 'JAGO',
  'id.co.bankbkemobile.digitalbank': 'SEABANK',
  'com.bcadigital.blu': 'BLU',
  'id.co.bankfama.android': 'SUPERBANK',
  'id.aladinbank.mobile': 'ALADIN',
  'com.bca': 'BCA',
  'com.bca.mybca.omni.android': 'BCA',
  'id.bmri.livin': 'LIVIN',
  'id.co.bri.brimo': 'BRIMO',
  'com.gojek.app': 'GOPAY',
  'com.gojek.gopay': 'GOPAY',
  'id.dana': 'DANA',
  'com.shopee.id': 'SHOPEEPAY',
  'com.shopeepay.id': 'SHOPEEPAY',
  'ovo.id': 'OVO',
  'com.telkom.mwallet': 'LINKAJA',
};

/// [n] as the parser reads it. The title is part of the body because it often
/// carries the direction ("Transfer Masuk"); the full stop keeps a name at
/// the end of the title apart from the text. A user-added app has no known
/// name, so its package name is the sender.
RawMessage rawMessageFor(BankNotification n) => RawMessage(
  body: n.title.isEmpty ? n.text : '${n.title}. ${n.text}',
  sender: kNotificationSenders[n.packageName] ?? n.packageName,
  receivedAt: n.postTime,
  source: MessageSourceKind.notification,
);
