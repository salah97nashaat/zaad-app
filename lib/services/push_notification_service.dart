import 'dart:io';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/config/app_config.dart';
import '../models/zad_models.dart';
import 'realtime_notification_service.dart';

/// Top-level handler required by firebase_messaging for background/terminated pushes.
@pragma('vm:entry-point')
Future<void> zaadFirebaseBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  } catch (_) {}
}

/// Manages Firebase Cloud Messaging (FCM) lock-screen push notifications
/// for Android & iOS at $0/month via role-based topics + Supabase Edge Function.
class PushNotificationService {
  static bool _initialized = false;
  static const List<String> _roleTopics = [
    'zaad_beneficiary',
    'zaad_proxy',
    'zaad_donor',
    'zaad_admin',
  ];

  static bool get _isMobile =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  static Future<void> init({VoidCallback? onIncomingPush}) async {
    if (_initialized || !_isMobile) return;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      FirebaseMessaging.onBackgroundMessage(zaadFirebaseBackgroundHandler);

      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      // Show heads-up notifications natively on iOS even while app is open
      await messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      // Subscribe every device to the general Zaad topic
      await messaging.subscribeToTopic('zaad_all');

      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        final notif = message.notification;
        final title = notif?.title ?? (message.data['title']?.toString() ?? '');
        final body = notif?.body ?? (message.data['body']?.toString() ?? '');
        if (Platform.isAndroid && (title.isNotEmpty || body.isNotEmpty)) {
          RealtimeNotificationService.showLiveAlert(
            title: title.isEmpty ? 'Zaad - زاد' : title,
            body: body,
          );
        }
        onIncomingPush?.call();
      });

      FirebaseMessaging.onMessageOpenedApp.listen((_) {
        onIncomingPush?.call();
      });

      _initialized = true;
    } catch (_) {
      // Safe no-op in headless tests or devices without Play Services
    }
  }

  /// Keeps the device subscribed ONLY to its active role topic + zaad_all.
  static Future<void> syncRoleTopics(UserRole? role) async {
    if (!_initialized || !_isMobile) return;
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.subscribeToTopic('zaad_all');
      final activeTopic = role != null ? 'zaad_${role.name}' : null;
      for (final topic in _roleTopics) {
        if (topic == activeTopic) {
          await messaging.subscribeToTopic(topic);
        } else {
          await messaging.unsubscribeFromTopic(topic);
        }
      }
    } catch (_) {}
  }

  /// Sends a real lock-screen push notification to target roles via Supabase Edge Function.
  static Future<bool> sendRolePush({
    required List<String> roles,
    required String title,
    required String body,
    String event = 'alert',
  }) async {
    if (!AppConfig.isSupabaseConfigured || roles.isEmpty) return false;
    try {
      final res = await Supabase.instance.client.functions.invoke(
        'push-notify',
        body: {
          'roles': roles,
          'title': title,
          'body': body,
          'event': event,
        },
      ).timeout(const Duration(seconds: 8));
      return res.status >= 200 && res.status < 300;
    } catch (_) {
      return false;
    }
  }
}
