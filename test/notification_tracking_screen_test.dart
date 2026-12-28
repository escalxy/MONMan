import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monman/core/theme/app_theme.dart';
import 'package:monman/data/database.dart';
import 'package:monman/data/providers.dart';
import 'package:monman/features/message_capture/notification_bridge.dart';
import 'package:monman/features/message_capture/notification_tracking_screen.dart';

class _FakeBridge implements NotificationBridge {
  bool access = false;
  int opened = 0;
  final custom = <String>[];

  @override
  Future<bool> hasAccess() async => access;

  @override
  Future<bool> openAccessSettings() async {
    opened++;
    return true;
  }

  @override
  void listen(void Function()? onAvailable) {}

  @override
  Future<List<BankNotification>> take() async => const [];

  @override
  Future<List<String>> customPackages() async => [...custom];

  @override
  Future<List<String>?> addCustomPackage(String packageName) async {
    custom.add(packageName);
    return [...custom];
  }

  @override
  Future<List<String>?> removeCustomPackage(String packageName) async {
    custom.remove(packageName);
    return [...custom];
  }

  @override
  Future<List<LaunchableApp>> launchableApps() async => const [
    LaunchableApp(packageName: 'com.bca', appName: 'BCA mobile'),
    LaunchableApp(packageName: 'com.example.bank', appName: 'Contoh Bank'),
  ];
}

void main() {
  late AppDatabase db;
  late _FakeBridge bridge;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    bridge = _FakeBridge();
  });
  tearDown(() => db.close());

  Future<void> pump(WidgetTester tester) async {
    // Tall enough for the whole page: ListView only builds what's on screen.
    tester.view.physicalSize = const Size(1080, 6000);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dbProvider.overrideWithValue(db),
          notificationBridgeProvider.overrideWithValue(bridge),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const NotificationTrackingScreen(),
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
  }

  testWidgets('the switch turns capture on and off', (tester) async {
    await pump(tester);

    await tester.tap(find.text('Track bank notifications'));
    await settle(tester);
    var settings = await tester.runAsync(db.getSettings);
    expect(settings!.messageCaptureEnabled, isTrue);

    await tester.tap(find.text('Track bank notifications'));
    await settle(tester);
    settings = await tester.runAsync(db.getSettings);
    expect(settings!.messageCaptureEnabled, isFalse);
    await unmount(tester);
  });

  testWidgets('shows Notification Access and rereads it on resume', (
    tester,
  ) async {
    await pump(tester);
    expect(find.textContaining('Not allowed'), findsOneWidget);

    await tester.tap(find.text('Open settings'));
    expect(bridge.opened, 1);

    bridge.access = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
    expect(find.text('Allowed'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('an app can be added and removed', (tester) async {
    await pump(tester);

    await tester.tap(find.text('Add an app'));
    await settle(tester);
    expect(find.text('BCA mobile'), findsNothing, reason: 'already built in');
    await tester.tap(find.text('Contoh Bank'));
    await settle(tester);
    expect(bridge.custom, ['com.example.bank']);
    expect(find.text('com.example.bank'), findsOneWidget);

    await tester.tap(find.byTooltip('Remove'));
    await settle(tester);
    expect(bridge.custom, isEmpty);
    expect(find.text('com.example.bank'), findsNothing);
    await unmount(tester);
  });
}

/// Lets real futures (the database) finish between frames — see
/// test/smoke_test.dart: no `pumpAndSettle` with live streams.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pump(const Duration(milliseconds: 400));
}
