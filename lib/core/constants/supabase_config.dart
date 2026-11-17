/// Connection details for your Supabase project
/// (Supabase dashboard → Project Settings → API).
///
/// The publishable (anon) key is designed to be public: every table has Row Level Security with no
/// policies, so the app can only reach data through the backend Edge Function.
/// NEVER put the service_role key in the app.
///
/// Values can also be passed at build time:
/// `flutter run --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_PUBLISHABLE_KEY=...`
class SupabaseConfig {
  static const String url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://zpmxgwrzsrevfuetmedf.supabase.co',
  );

  /// The project's publishable key (`sb_publishable_...`) or legacy anon key.
  static const String publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_OO04CNe8mj6tMMJCzkSTEw_pUkxCCkA',
  );

  /// Name of the backend Edge Function (supabase/functions/api).
  static const String backendFunction = 'api';

  /// Deep link that password-reset links open
  /// (also listed in Supabase → Authentication → URL Configuration → Redirect URLs).
  static const String authRedirectUrl = 'io.careermate.app://login-callback';

  static bool get isConfigured =>
      !url.contains('YOUR-PROJECT-REF') &&
      !publishableKey.contains('YOUR-PUBLISHABLE-KEY');
}
