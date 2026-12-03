import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;
import '../config/supabase_config.dart';

class AuthUser {
  final String id;
  final String name;
  final String handle;
  final String email;
  final String provider; // 'email' | 'google'
  final DateTime createdAt;

  const AuthUser({
    required this.id,
    required this.name,
    required this.handle,
    required this.email,
    this.provider = 'email',
    required this.createdAt,
  });

  bool get isGoogle => provider == 'google';

  String get maskedEmail {
    final parts = email.split('@');
    if (parts.length != 2 || parts[0].isEmpty) return email;
    final local = parts[0];
    final prefix = local.length <= 2 ? local[0] : local.substring(0, 2);
    return '$prefix***@${parts[1]}';
  }
}

class AuthResult {
  final bool ok;
  final String? error;
  final AuthUser? user;

  /// Cadastro feito, mas o Supabase exige confirmação por e-mail antes do login.
  final bool needsEmailConfirmation;

  /// Fluxo redirecionou para fora do app (ex.: tela do Google).
  final bool redirected;

  const AuthResult({
    required this.ok,
    this.error,
    this.user,
    this.needsEmailConfirmation = false,
    this.redirected = false,
  });
}

/// Contrato do provedor de contas. Em produção usa o Supabase Auth;
/// nos testes usa uma implementação em memória.
abstract class AuthBackend {
  AuthUser? get currentUser;
  Stream<AuthUser?> get userChanges;
  Future<AuthResult> signUp({
    required String name,
    required String handle,
    required String email,
    required String password,
  });
  Future<AuthResult> signIn({required String email, required String password});
  Future<AuthResult> signInWithGoogle();
  Future<AuthResult> sendPasswordReset(String email);
  Future<AuthResult> updatePassword({
    required String email,
    required String currentPassword,
    required String newPassword,
  });
  Future<void> signOut();
}

/// Backend usado quando o Supabase não está disponível (ex.: testes de widget).
class UnavailableAuthBackend implements AuthBackend {
  static const _msg = 'Serviço de contas indisponível no momento.';

  @override
  AuthUser? get currentUser => null;
  @override
  Stream<AuthUser?> get userChanges => const Stream.empty();
  @override
  Future<AuthResult> signUp({
    required String name,
    required String handle,
    required String email,
    required String password,
  }) async => const AuthResult(ok: false, error: _msg);
  @override
  Future<AuthResult> signIn({
    required String email,
    required String password,
  }) async => const AuthResult(ok: false, error: _msg);
  @override
  Future<AuthResult> signInWithGoogle() async =>
      const AuthResult(ok: false, error: _msg);
  @override
  Future<AuthResult> sendPasswordReset(String email) async =>
      const AuthResult(ok: false, error: _msg);
  @override
  Future<AuthResult> updatePassword({
    required String email,
    required String currentPassword,
    required String newPassword,
  }) async => const AuthResult(ok: false, error: _msg);
  @override
  Future<void> signOut() async {}
}

/// Supabase Auth: senhas com hash bcrypt no servidor, sessão JWT com refresh
/// automático e login social com Google (OAuth + PKCE).
class SupabaseAuthBackend implements AuthBackend {
  sb.GoTrueClient get _auth => sb.Supabase.instance.client.auth;

  static AuthUser? _map(sb.User? u) {
    if (u == null) return null;
    final meta = u.userMetadata ?? const {};
    final email = u.email ?? '';
    final rawName =
        (meta['full_name'] as String?) ??
        (meta['name'] as String?) ??
        (email.contains('@') ? email.split('@').first : 'Otaku');
    final rawHandle = (meta['handle'] as String?)?.trim();
    final handle =
        (rawHandle != null && rawHandle.isNotEmpty)
            ? rawHandle
            : '@${rawName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '')}';
    final provider = (u.appMetadata['provider'] as String?) ?? 'email';
    return AuthUser(
      id: u.id,
      name: rawName,
      handle: handle.length > 1 ? handle : '@anipulse',
      email: email,
      provider: provider,
      createdAt: DateTime.tryParse(u.createdAt) ?? DateTime.now(),
    );
  }

  static String _translate(Object e) {
    final raw = e is sb.AuthException ? e.message : e.toString();
    final m = raw.toLowerCase();
    if (m.contains('invalid login credentials')) {
      return 'E-mail ou senha inválidos.';
    }
    if (m.contains('email not confirmed')) {
      return 'Confirme seu e-mail pelo link que enviamos antes de entrar.';
    }
    if (m.contains('already registered') || m.contains('already been registered')) {
      return 'Já existe uma conta com este e-mail.';
    }
    if (m.contains('rate limit') || m.contains('too many')) {
      return 'Muitas tentativas. Aguarde um pouco e tente de novo.';
    }
    if (m.contains('provider is not enabled') ||
        m.contains('unsupported provider')) {
      return 'Login com Google ainda não foi ativado no Supabase.';
    }
    if (m.contains('password should be') || m.contains('weak password')) {
      return 'Senha fraca. Use pelo menos 8 caracteres com letras e números.';
    }
    if (m.contains('failed host lookup') ||
        m.contains('socketexception') ||
        m.contains('clientexception') ||
        m.contains('xmlhttprequest')) {
      return 'Sem conexão com o servidor. Verifique sua internet.';
    }
    return 'Não foi possível concluir: $raw';
  }

  @override
  AuthUser? get currentUser => _map(_auth.currentUser);

  @override
  Stream<AuthUser?> get userChanges =>
      _auth.onAuthStateChange.map((state) => _map(state.session?.user));

  @override
  Future<AuthResult> signUp({
    required String name,
    required String handle,
    required String email,
    required String password,
  }) async {
    try {
      final res = await _auth.signUp(
        email: email,
        password: password,
        data: {'full_name': name, 'handle': handle},
        emailRedirectTo: kIsWeb ? Uri.base.origin : SupabaseConfig.mobileRedirectUrl,
      );
      final user = _map(res.user);
      if (res.session == null) {
        return AuthResult(ok: true, user: user, needsEmailConfirmation: true);
      }
      return AuthResult(ok: true, user: user);
    } catch (e) {
      return AuthResult(ok: false, error: _translate(e));
    }
  }

  @override
  Future<AuthResult> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final res = await _auth.signInWithPassword(
        email: email,
        password: password,
      );
      return AuthResult(ok: true, user: _map(res.user));
    } catch (e) {
      return AuthResult(ok: false, error: _translate(e));
    }
  }

  @override
  Future<AuthResult> signInWithGoogle() async {
    try {
      final launched = await _auth.signInWithOAuth(
        sb.OAuthProvider.google,
        redirectTo: kIsWeb ? Uri.base.origin : SupabaseConfig.mobileRedirectUrl,
        authScreenLaunchMode:
            kIsWeb
                ? sb.LaunchMode.platformDefault
                : sb.LaunchMode.externalApplication,
      );
      if (!launched) {
        return const AuthResult(
          ok: false,
          error: 'Não foi possível abrir a tela de login do Google.',
        );
      }
      return const AuthResult(ok: true, redirected: true);
    } catch (e) {
      return AuthResult(ok: false, error: _translate(e));
    }
  }

  @override
  Future<AuthResult> sendPasswordReset(String email) async {
    try {
      await _auth.resetPasswordForEmail(
        email,
        redirectTo: kIsWeb ? Uri.base.origin : SupabaseConfig.mobileRedirectUrl,
      );
      return const AuthResult(ok: true);
    } catch (e) {
      return AuthResult(ok: false, error: _translate(e));
    }
  }

  @override
  Future<AuthResult> updatePassword({
    required String email,
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      // Reautentica para provar que é o dono da conta antes de trocar a senha.
      await _auth.signInWithPassword(email: email, password: currentPassword);
      await _auth.updateUser(sb.UserAttributes(password: newPassword));
      return AuthResult(ok: true, user: currentUser);
    } catch (e) {
      final msg = _translate(e);
      return AuthResult(
        ok: false,
        error:
            msg == 'E-mail ou senha inválidos.' ? 'Senha atual incorreta.' : msg,
      );
    }
  }

  @override
  Future<void> signOut() => _auth.signOut();
}

/// Serviço de autenticação do AniPulse (fachada sobre o [AuthBackend]).
/// - Validação forte de e-mail/senha antes de chamar o servidor.
/// - Trava local anti força bruta (5 erros -> 2 minutos).
/// - Notifica a UI sempre que a sessão muda (inclusive no retorno do Google).
class AuthService extends ChangeNotifier {
  AuthService._();
  static final AuthService instance = AuthService._();

  static const _maxFailedAttempts = 5;
  static const _lockoutDuration = Duration(minutes: 2);

  AuthBackend? _backend;
  StreamSubscription<AuthUser?>? _sub;
  AuthUser? _currentUser;
  bool _loaded = false;
  int _failedAttempts = 0;
  DateTime? _lockedUntil;

  AuthUser? get currentUser => _currentUser;
  bool get isAuthenticated => _currentUser != null;
  bool get isLoaded => _loaded;
  bool get isCloudAvailable => _backend is! UnavailableAuthBackend;
  String get activeScopeId => _currentUser?.id ?? 'guest';

  AuthBackend get _b =>
      _backend ??=
          SupabaseConfig.isReady ? SupabaseAuthBackend() : UnavailableAuthBackend();

  /// Usado em testes para trocar o provedor de contas.
  @visibleForTesting
  void useBackend(AuthBackend backend) {
    _sub?.cancel();
    _sub = null;
    _backend = backend;
    _loaded = false;
    _currentUser = null;
    _failedAttempts = 0;
    _lockedUntil = null;
  }

  static String? validateEmail(String raw) {
    final email = raw.trim().toLowerCase();
    final regex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    if (email.isEmpty) return 'Informe seu e-mail.';
    if (!regex.hasMatch(email)) return 'Digite um e-mail válido.';
    return null;
  }

  static String? validatePassword(String password) {
    if (password.length < 8) {
      return 'A senha deve ter pelo menos 8 caracteres.';
    }
    if (password.length > 72) {
      return 'A senha deve ter no máximo 72 caracteres.';
    }
    if (!RegExp(r'[A-Z]').hasMatch(password)) {
      return 'Inclua ao menos 1 letra maiúscula.';
    }
    if (!RegExp(r'[a-z]').hasMatch(password)) {
      return 'Inclua ao menos 1 letra minúscula.';
    }
    if (!RegExp(r'[0-9]').hasMatch(password)) {
      return 'Inclua ao menos 1 número.';
    }
    return null;
  }

  static int passwordStrength(String password) {
    var score = 0;
    if (password.length >= 8) score++;
    if (RegExp(r'[A-Z]').hasMatch(password) &&
        RegExp(r'[a-z]').hasMatch(password)) {
      score++;
    }
    if (RegExp(r'[0-9]').hasMatch(password)) score++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(password) || password.length >= 12) {
      score++;
    }
    return score; // 0..4
  }

  static String normalizeHandle(String? handle, String name) {
    final source =
        (handle != null && handle.trim().isNotEmpty) ? handle.trim() : name;
    final clean = source
        .toLowerCase()
        .replaceAll('@', '')
        .replaceAll(RegExp(r'[^a-z0-9_]'), '');
    final body = clean.isEmpty ? 'anipulse' : clean;
    return '@${body.length > 30 ? body.substring(0, 30) : body}';
  }

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    final backend = _b;
    _currentUser = backend.currentUser;
    _sub ??= backend.userChanges.listen(
      (user) {
        if (user?.id == _currentUser?.id) {
          _currentUser = user;
          return;
        }
        _currentUser = user;
        notifyListeners();
      },
      onError: (Object e) => debugPrint('Erro no estado de autenticação: $e'),
    );
    notifyListeners();
  }

  String? _lockMessage() {
    if (_lockedUntil != null && DateTime.now().isBefore(_lockedUntil!)) {
      final secs = _lockedUntil!.difference(DateTime.now()).inSeconds;
      return 'Muitas tentativas. Aguarde ${secs}s para tentar novamente.';
    }
    return null;
  }

  void _registerFailure() {
    _failedAttempts++;
    if (_failedAttempts >= _maxFailedAttempts) {
      _lockedUntil = DateTime.now().add(_lockoutDuration);
      _failedAttempts = 0;
    }
  }

  void _onSuccess(AuthUser? user) {
    _failedAttempts = 0;
    _lockedUntil = null;
    if (user != null) _currentUser = user;
    notifyListeners();
  }

  Future<AuthResult> register({
    required String name,
    required String email,
    required String password,
    String? handle,
  }) async {
    await ensureLoaded();
    final cleanName = name.trim();
    if (cleanName.length < 2 || cleanName.length > 60) {
      return const AuthResult(
        ok: false,
        error: 'Digite seu nome (entre 2 e 60 caracteres).',
      );
    }
    final emailErr = validateEmail(email);
    if (emailErr != null) return AuthResult(ok: false, error: emailErr);
    final passErr = validatePassword(password);
    if (passErr != null) return AuthResult(ok: false, error: passErr);

    final result = await _b.signUp(
      name: cleanName,
      handle: normalizeHandle(handle, cleanName),
      email: email.trim().toLowerCase(),
      password: password,
    );
    if (result.ok && !result.needsEmailConfirmation) {
      _onSuccess(result.user);
    }
    return result;
  }

  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    await ensureLoaded();
    final locked = _lockMessage();
    if (locked != null) return AuthResult(ok: false, error: locked);

    final emailErr = validateEmail(email);
    if (emailErr != null) return AuthResult(ok: false, error: emailErr);
    if (password.isEmpty) {
      return const AuthResult(ok: false, error: 'Informe sua senha.');
    }

    final result = await _b.signIn(
      email: email.trim().toLowerCase(),
      password: password,
    );
    if (result.ok) {
      _onSuccess(result.user);
    } else {
      _registerFailure();
    }
    return result;
  }

  Future<AuthResult> loginWithGoogle() async {
    await ensureLoaded();
    return _b.signInWithGoogle();
  }

  Future<AuthResult> sendPasswordReset(String email) async {
    await ensureLoaded();
    final emailErr = validateEmail(email);
    if (emailErr != null) return AuthResult(ok: false, error: emailErr);
    return _b.sendPasswordReset(email.trim().toLowerCase());
  }

  Future<AuthResult> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _currentUser;
    if (user == null) {
      return const AuthResult(ok: false, error: 'Faça login primeiro.');
    }
    if (user.isGoogle) {
      return const AuthResult(
        ok: false,
        error: 'Conta do Google: a senha é gerenciada pelo Google.',
      );
    }
    final passErr = validatePassword(newPassword);
    if (passErr != null) return AuthResult(ok: false, error: passErr);
    if (newPassword == currentPassword) {
      return const AuthResult(
        ok: false,
        error: 'A nova senha precisa ser diferente da atual.',
      );
    }
    return _b.updatePassword(
      email: user.email,
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
  }

  Future<void> logout() async {
    try {
      await _b.signOut();
    } catch (e) {
      debugPrint('Erro ao sair da conta: $e');
    }
    _currentUser = null;
    notifyListeners();
  }
}
