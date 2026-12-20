import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/config/app_config.dart';

class TelegramNotifier {
  static const _kTokenKey = 'zad_tg_bot_token';
  static const _kChatIdKey = 'zad_tg_chat_id';

  static Future<({String token, String chatId})> loadConfig() async {
    final prefs = await SharedPreferences.getInstance();
    return (
      token: prefs.getString(_kTokenKey) ?? '',
      chatId: prefs.getString(_kChatIdKey) ?? '',
    );
  }

  static Future<void> saveConfig(String token, String chatId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kTokenKey, token.trim());
    await prefs.setString(_kChatIdKey, chatId.trim());
  }

  /// Sends instant admin notifications via Supabase Edge Function (if live)
  /// or directly via Telegram Bot API if configured in Admin Settings.
  static Future<bool> notify({
    required String event,
    required String title,
    required String message,
  }) async {
    try {
      if (AppConfig.isSupabaseConfigured) {
        final res = await Supabase.instance.client.functions.invoke(
          'telegram-notify',
          body: {'event': event, 'title': title, 'message': message},
        );
        if (res.status >= 200 && res.status < 300) return true;
      }

      final cfg = await loadConfig();
      if (cfg.token.isEmpty || cfg.chatId.isEmpty) return false;

      final uri = Uri.parse(
        'https://api.telegram.org/bot${cfg.token}/sendMessage',
      );
      final text = '🌿 *زاد (Zad) — $title*\n📌 `$event`\n$message';
      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'chat_id': cfg.chatId,
          'text': text,
          'parse_mode': 'Markdown',
        }),
      );
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (_) {
      return false;
    }
  }
}
