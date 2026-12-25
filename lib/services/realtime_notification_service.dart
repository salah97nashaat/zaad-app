import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Fires instant native Android/iOS notifications with sound & heads-up alerts
/// at $0 server cost (safe no-op during automated unit tests).
class RealtimeNotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;
  static final _rng = Random();

  static Future<void> init() async {
    if (_initialized || kIsWeb) return;
    try {
      const androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');
      const iosSettings = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );
      const settings = InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      );
      await _plugin.initialize(settings);

      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidImpl?.requestNotificationsPermission();
      await androidImpl?.createNotificationChannel(
        const AndroidNotificationChannel(
          'zad_user_live',
          'إشعارات زاد اللحظية',
          description: 'Real-time alerts for food surplus, claims & broadcasts',
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
        ),
      );
      _initialized = true;
    } catch (_) {
      // Safe fallback in headless test environments
    }
  }

  static Future<void> showLiveAlert({
    required String title,
    required String body,
    bool isAdminAlert = false,
  }) async {
    if (!_initialized || kIsWeb) return;
    try {
      final androidDetails = AndroidNotificationDetails(
        isAdminAlert ? 'zad_admin_live' : 'zad_user_live',
        isAdminAlert ? 'إشعارات إدارة زاد اللحظية' : 'إشعارات زاد اللحظية',
        channelDescription: 'Real-time alerts for food surplus, claims & donations',
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
        styleInformation: BigTextStyleInformation(body),
      );
      const iosDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );
      await _plugin.show(
        _rng.nextInt(1000000),
        title,
        body,
        NotificationDetails(android: androidDetails, iOS: iosDetails),
      );
    } catch (_) {
      // Ignore in test environments
    }
  }
}
