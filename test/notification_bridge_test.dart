import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monman/features/message_capture/notification_bridge.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('monman/sms');
  const bridge = NotificationBridge();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  void answer(Object? Function(MethodCall call) handler) {
    messenger.setMockMethodCallHandler(channel, (call) async => handler(call));
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  }

  test('take decodes captured notifications', () async {
    answer(
      (_) => [
        {
          'packageName': 'com.bca',
          'title': 'BCA',
          'text': 'Transfer Rp50.000 berhasil',
          'postTime': 1700000000000,
        },
      ],
    );
    final n = (await bridge.take()).single;
    expect(n.packageName, 'com.bca');
    expect(n.title, 'BCA');
    expect(n.text, 'Transfer Rp50.000 berhasil');
    expect(n.postTime.millisecondsSinceEpoch, 1700000000000);
  });

  test('adding sends the package name and returns the new list', () async {
    MethodCall? sent;
    answer((call) {
      sent = call;
      return ['com.example.bank'];
    });
    expect(await bridge.addCustomPackage('com.example.bank'), [
      'com.example.bank',
    ]);
    expect(sent!.method, 'addCustomPackage');
    expect(sent!.arguments, {'packageName': 'com.example.bank'});
  });

  test('a rejected package name answers null', () async {
    answer((_) => throw PlatformException(code: 'invalid_package'));
    expect(await bridge.addCustomPackage('nope'), isNull);
  });

  test('without an Android host every read is empty or false', () async {
    expect(await bridge.hasAccess(), isFalse);
    expect(await bridge.openAccessSettings(), isFalse);
    expect(await bridge.take(), isEmpty);
    expect(await bridge.customPackages(), isEmpty);
    expect(await bridge.launchableApps(), isEmpty);
  });
}
