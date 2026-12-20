/// Zaad Live Zero-Cost Serverless Configuration (Supabase Free Tier)
class AppConfig {
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://xihxmfughuqxbvzsulta.supabase.co',
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'sb_publishable_kO0TWhtqWeYFks4QsmPB_g_ZBvSYOYD',
  );

  static bool get isSupabaseConfigured =>
      supabaseUrl.trim().isNotEmpty && supabaseAnonKey.trim().isNotEmpty;

  /// Default map center (Istanbul — gracefully replaced by user GPS if granted)
  static const double defaultLat = 41.015137;
  static const double defaultLng = 28.979530;

  /// Default Admin WhatsApp number (editable anytime from Admin Panel)
  static const String defaultAdminWhatsapp = '905342595593';
}
