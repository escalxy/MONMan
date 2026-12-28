import 'package:flutter/services.dart';

/// A bank or e-wallet notification the Android listener kept.
class BankNotification {
  const BankNotification({
    required this.packageName,
    required this.title,
    required this.text,
    required this.postTime,
  });

  final String packageName;
  final String title;
  final String text;
  final DateTime postTime;
}

/// An app with a launcher icon, for picking extra apps to read.
class LaunchableApp {
  const LaunchableApp({required this.packageName, required this.appName});

  final String packageName;
  final String appName;
}

/// Notification capture over the `monman/sms` message capture channel
/// (`NotificationMethods.kt`). Without an Android host every read answers
/// empty or false, and nothing throws.
class NotificationBridge {
  const NotificationBridge();

  static const _channel = MethodChannel('monman/sms');

  /// Whether Android's Notification Access is granted to MONMan.
  Future<bool> hasAccess() async =>
      await _invoke<bool>('hasNotificationAccess') ?? false;

  /// False when the settings page couldn't be opened.
  Future<bool> openAccessSettings() async =>
      await _invoke<bool>('openNotificationAccessSettings') ?? false;

  /// Calls [onAvailable] when new captures are waiting; null stops. Call
  /// [take] once after subscribing too, for those captured before.
  void listen(void Function()? onAvailable) {
    _channel.setMethodCallHandler(
      onAvailable == null
          ? null
          : (call) async {
              if (call.method == 'notificationsAvailable') onAvailable();
            },
    );
  }

  /// Removes and returns the waiting captures, oldest first.
  Future<List<BankNotification>> take() async => [
    for (final r in await _rows('takeNotifications'))
      BankNotification(
        packageName: r['packageName'] as String,
        title: r['title'] as String,
        text: r['text'] as String,
        postTime: DateTime.fromMillisecondsSinceEpoch(
          (r['postTime'] as num).toInt(),
        ),
      ),
  ];

  /// User-added package names, on top of the built-in bank and e-wallet apps.
  Future<List<String>> customPackages() async =>
      _strings(await _invoke<List<Object?>>('customPackages'));

  /// The new list, or null if [packageName] was rejected or nothing saved.
  Future<List<String>?> addCustomPackage(String packageName) =>
      _change('addCustomPackage', packageName);

  /// The new list, or null if nothing was saved.
  Future<List<String>?> removeCustomPackage(String packageName) =>
      _change('removeCustomPackage', packageName);

  /// Installed apps with a launcher icon, sorted by name.
  Future<List<LaunchableApp>> launchableApps() async => [
    for (final r in await _rows('launchableApps'))
      LaunchableApp(
        packageName: r['packageName'] as String,
        appName: r['appName'] as String,
      ),
  ];

  Future<List<String>?> _change(String method, String packageName) async {
    final list = await _invoke<List<Object?>>(method, {
      'packageName': packageName,
    });
    return list == null ? null : _strings(list);
  }

  List<String> _strings(List<Object?>? list) => [
    for (final s in list ?? const <Object?>[]) s as String,
  ];

  Future<List<Map<Object?, Object?>>> _rows(String method) async => [
    for (final r in await _invoke<List<Object?>>(method) ?? const <Object?>[])
      if (r is Map) r,
  ];

  Future<T?> _invoke<T>(String method, [Map<String, Object>? args]) async {
    try {
      return await _channel.invokeMethod<T>(method, args);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}
