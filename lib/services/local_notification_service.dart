import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Optional Android notifications must never block core app startup.
class LocalNotificationService {
  LocalNotificationService._();

  static final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  static const String androidIcon = 'ic_velora_notification';

  static Future<void>? _initialization;
  static bool _ready = false;

  static bool get isReady => _ready;

  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<void> init() {
    if (!isSupported) {
      return Future<void>.value();
    }

    return _initialization ??= _initialize();
  }

  static Future<void> _initialize() async {
    try {
      const settings = InitializationSettings(
        android: AndroidInitializationSettings(androidIcon),
      );

      final initialized = await _notifications
          .initialize(settings)
          .timeout(const Duration(seconds: 10));

      if (initialized != true) {
        debugPrint('VELORA: Local notifications unavailable.');
        return;
      }

      final android = _notifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();

      final granted = await android?.requestNotificationsPermission();

      _ready = granted == true;

      if (!_ready) {
        debugPrint('VELORA: Notification permission unavailable.');
      }
    } catch (error) {
      _ready = false;
      debugPrint(
        'VELORA: Local notification initialization failed '
        '(${error.runtimeType}).',
      );
    }
  }

  static Future<void> showNotification({
    required String title,
    required String body,
  }) async {
    if (!isSupported || !_ready) {
      return;
    }

    const androidDetails = AndroidNotificationDetails(
      'velora_alerts',
      'Velora Alerts',
      channelDescription: 'Smart inventory alerts from Velora',
      importance: Importance.high,
      priority: Priority.high,
      icon: androidIcon,
    );

    const details = NotificationDetails(android: androidDetails);

    try {
      await _notifications.show(
        DateTime.now().millisecondsSinceEpoch ~/ 1000,
        title,
        body,
        details,
      );
    } catch (error) {
      debugPrint(
        'VELORA: Local notification delivery failed '
        '(${error.runtimeType}).',
      );
    }
  }
}
