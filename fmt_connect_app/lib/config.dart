/// Build-time + runtime configuration.
///
/// The Supabase URL and anon key are the public (client-side) values —
/// the same ones the web dashboard ships as NEXT_PUBLIC_*. Row Level
/// Security keeps every query scoped to the signed-in member's account.
class AppConfig {
  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://unlmwsrqjhnbvcttelqm.supabase.co',
  );

  static const supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue:
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InVubG13c3JxamhuYnZjdHRlbHFtIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTE5Njc0NjEsImV4cCI6MjEwNzU0MzQ2MX0.lVGXEM17L8Ajp7bFeFGYjAyOl4bFv0ZMf7K7TQfD8_g',
  );

  /// The deployed FMT Connect web app (Vercel). Sending messages goes
  /// through its API routes because the WhatsApp token never leaves the
  /// server. Can be changed from the login screen / Settings.
  static const defaultApiBase = String.fromEnvironment(
    'API_BASE',
    defaultValue: 'https://crm-v1-gamma-rouge.vercel.app',
  );

  /// Project ref — names the auth cookie `sb-<ref>-auth-token` that the
  /// Next.js API routes read.
  static String get projectRef => Uri.parse(supabaseUrl).host.split('.').first;

  static const chatMediaBucket = 'chat-media';
}
