/// Supabase connection. Publishable key is safe for client apps
/// (Row Level Security in supabase/schema.sql restricts each user to their own rows).
class AppConfig {
  static const String supabaseUrl = 'https://hqlgdyldznyzvkcvxzjd.supabase.co';
  static const String supabaseAnonKey =
      'sb_publishable_ma9PwGVmkw08-SQ39HrgfQ_tJAOjEbS';

  static bool get syncEnabled => supabaseAnonKey.isNotEmpty;
}
