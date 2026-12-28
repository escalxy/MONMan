import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Guards that no MONMan build requests an SMS permission.
///
/// READ_SMS is what Google acts on — not whether Auto money tracking is
/// switched on. Play Protect blocks APKs installed from a browser or file
/// manager that request it (India and other regions; it made 1.1.0 drop
/// SMS capture), and Play accepts it only with an approved SMS declaration.
/// So no manifest declares it — not main, debug, profile, nor the obsolete
/// src/sms overlay — and android/app/build.gradle.kts no longer has a
/// `MONMAN_SMS` (formerly `XPENC_SMS`) switch that merged one in.
///
/// The Dart tests drive capture through fakes, so nothing else would fail if
/// a manifest, Gradle or a workflow quietly brought the SMS build back.
/// Bringing it back is a deliberate decision: the Play Protect block for
/// sideloaded installs and, for Play, an approved SMS declaration.
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('the main manifest requests no SMS permission', () {
    final manifest = read('android/app/src/main/AndroidManifest.xml');
    expect(
      manifest.contains('android.permission.READ_SMS'),
      isFalse,
      reason: 'In the main manifest every build, Play included, gets it.',
    );
  });

  test('no manifest in any source set requests an SMS permission', () {
    final dirs = Directory(
      'android/app/src',
    ).listSync().whereType<Directory>().toList();
    final names = {for (final d in dirs) d.path.split(RegExp(r'[/\\]')).last};
    // The source sets this guard was written for; a missing one would mean
    // the loop below silently checks less than it claims to.
    expect(names, containsAll(<String>['main', 'debug', 'profile', 'sms']));
    for (final dir in dirs) {
      final manifest = File('${dir.path}/AndroidManifest.xml');
      if (!manifest.existsSync()) continue;
      final text = manifest.readAsStringSync();
      for (final permission in [
        'android.permission.READ_SMS',
        'android.permission.RECEIVE_SMS',
      ]) {
        expect(
          text.contains(permission),
          isFalse,
          reason: '${manifest.path} declares $permission: no MONMan build '
              'may. Play Protect blocks sideloaded installs that ask for it '
              'and Play needs an approved SMS declaration.',
        );
      }
    }
  });

  test('Gradle has no switch that merges an SMS manifest', () {
    final gradle = read('android/app/build.gradle.kts');
    expect(gradle.contains('MONMAN_SMS'), isFalse);
    expect(gradle.contains('XPENC_SMS'), isFalse);
    expect(gradle.contains('src/sms/AndroidManifest.xml'), isFalse);
  });

  test('no release channel builds with an SMS flag', () {
    final channels = <String, String>{
      for (final f in Directory('.github/workflows').listSync())
        if (f is File && f.path.endsWith('.yml'))
          f.uri.pathSegments.last: f.readAsStringSync(),
      'F-Droid recipe': read('docs/fdroid/metadata-com.yash.xpenc.yml'),
      'Play AAB checklist': read('docs/playstore/release-checklist.md'),
    };
    expect(
      channels.keys,
      containsAll(<String>['beta-release.yml', 'build-apk.yml', 'release.yml']),
    );
    for (final MapEntry(key: channel, value: text) in channels.entries) {
      for (final flag in ['MONMAN_SMS', 'XPENC_SMS', 'allow-read-sms']) {
        expect(
          text.contains(flag),
          isFalse,
          reason: '$channel mentions $flag: no MONMan build ships the SMS '
              'permission any more.',
        );
      }
    }
  });

  test('the MONMan build-apk artifact is still a workflow artifact', () {
    final apk = read('.github/workflows/build-apk.yml');
    // Still a downloadable workflow artifact, not a store release.
    expect(apk, contains('upload-artifact'));
    expect(apk, contains('name: monman-release-apk'));
  });

  test('the beta ships only its normal APKs, all SMS-free', () {
    final beta = read('.github/workflows/beta-release.yml');
    final builds = beta
        .split('\n')
        .where((l) => l.contains('flutter build apk'))
        .toList();
    expect(builds, hasLength(1), reason: 'one normal split-per-abi build');
    expect(builds.single, contains('--split-per-abi'));
    for (final asset in [
      'release/xpenc-beta-arm64-v8a.apk',
      'release/xpenc-beta-armeabi-v7a.apk',
      'release/xpenc-beta-x86_64.apk',
    ]) {
      expect(beta, contains(asset));
    }
    expect(beta.contains('xpenc-beta-sms'), isFalse);
    expect(beta, contains('Verify no APK requests an SMS permission'));
    // verify_apk.sh fails any APK that declares READ_SMS, with no exception.
    final verify = read('tool/verify_apk.sh');
    expect(verify, contains('READ_SMS declared -- no MONMan build may'));
    expect(verify, contains('RECEIVE_SMS declared'));
    expect(verify.contains('allow-read-sms'), isFalse);
  });

  test('MainActivity carries no SMS code', () {
    final kotlin = read(
      'android/app/src/main/kotlin/com/monman/app/MainActivity.kt',
    );
    // The inbox is read in SmsChannel.kt, and only there.
    expect(kotlin.contains('Telephony'), isFalse);
    expect(kotlin.contains('Manifest.permission'), isFalse);
  });

  test('SmsChannel only reads: no sending, writing or deleting', () {
    final kotlin = read(
      'android/app/src/main/kotlin/com/monman/app/SmsChannel.kt',
    );
    for (final call in [
      'SmsManager',
      '.insert(',
      '.update(',
      '.delete(',
      'BroadcastReceiver',
    ]) {
      expect(kotlin.contains(call), isFalse, reason: call);
    }
  });

  test('Kotlin package matches its directory and the Gradle namespace', () {
    final kotlin = read(
      'android/app/src/main/kotlin/com/monman/app/MainActivity.kt',
    );
    final gradle = read('android/app/build.gradle.kts');

    expect(kotlin, contains('package com.monman.app'));
    expect(gradle, contains('namespace = "com.monman.app"'));
    expect(gradle, contains('applicationId = "com.monman.app"'));
  });
}
