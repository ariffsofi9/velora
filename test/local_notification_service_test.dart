import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:velora/services/local_notification_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
  });

  test('notification icon uses dedicated drawable resource', () {
    expect(LocalNotificationService.androidIcon, 'ic_velora_notification');

    final icon = File(
      'android/app/src/main/res/drawable/ic_velora_notification.xml',
    );

    expect(icon.existsSync(), isTrue);
    expect(icon.readAsStringSync(), contains('#FFFFFFFF'));
  });

  test('release configuration retains notification drawable', () {
    final keep = File(
      'android/app/src/main/res/raw/velora_notification_keep.xml',
    );

    expect(keep.existsSync(), isTrue);
    expect(
      keep.readAsStringSync(),
      contains('@drawable/ic_velora_notification'),
    );
  });

  test('unsupported platform skips Android initialization', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;

    expect(LocalNotificationService.isSupported, isFalse);

    await LocalNotificationService.init();

    expect(LocalNotificationService.isReady, isFalse);
  });

  test('unavailable service safely skips notification delivery', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;

    await LocalNotificationService.showNotification(
      title: 'Synthetic test',
      body: 'No real notification should be delivered.',
    );

    expect(LocalNotificationService.isReady, isFalse);
  });

  test('Android plugin failure does not escape initialization', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;

    await expectLater(LocalNotificationService.init(), completes);

    expect(LocalNotificationService.isReady, isFalse);
  });

  test('optional notifications do not block runApp', () {
    final source = File('lib/main.dart').readAsStringSync();

    expect(
      source,
      isNot(contains('unawaited(LocalNotificationService.init());')),
    );

    expect(source, isNot(contains('await LocalNotificationService.init();')));

    expect(source, contains('await initializeVeloraFirebase('));
  });
}
