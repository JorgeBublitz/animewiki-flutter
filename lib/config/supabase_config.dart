/// Configuração pública do Supabase do AniPulse.
///
/// A URL e a chave *publishable* são públicas por design (vão para o app
/// cliente) e só dão acesso ao que as políticas RLS permitem.
/// Nunca coloque aqui a `service_role` / secret key nem a senha do banco.
///
/// É possível sobrescrever em build:
///   flutter build web --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_PUBLISHABLE_KEY=...
class SupabaseConfig {
  static const String url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://qypdhylbiloweawmvxzb.supabase.co',
  );

  static const String publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_BeUK54kVCLTTDD3akLRZAQ_lJTwbxsA',
  );

  /// Deep link usado no Android/iOS para voltar do login do Google.
  static const String mobileRedirectUrl = 'io.anipulse.app://login-callback';

  /// Marcado como `true` após `Supabase.initialize` concluir com sucesso.
  static bool isReady = false;
}
