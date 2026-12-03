import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AuthUser {
  final String id;
  final String name;
  final String handle;
  final String email;
  final DateTime createdAt;

  const AuthUser({
    required this.id,
    required this.name,
    required this.handle,
    required this.email,
    required this.createdAt,
  });

  String get maskedEmail {
    final parts = email.split('@');
    if (parts.length != 2) return email;
    final local = parts[0];
    final prefix = local.length <= 2 ? local[0] : local.substring(0, 2);
    return '$prefix***@${parts[1]}';
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'handle': handle,
    'email': email,
    'createdAt': createdAt.toIso8601String(),
  };

  factory AuthUser.fromJson(Map<String, dynamic> json) => AuthUser(
    id: (json['id'] as String?) ?? '',
    name: (json['name'] as String?) ?? '',
    handle: (json['handle'] as String?) ?? '',
    email: (json['email'] as String?) ?? '',
    createdAt:
        DateTime.tryParse((json['createdAt'] as String?) ?? '') ??
        DateTime.now(),
  );
}

class AuthResult {
  final bool ok;
  final String? error;
  final AuthUser? user;

  const AuthResult({required this.ok, this.error, this.user});
}

/// Serviço de autenticação segura local (pronto para sincronização futura em nuvem).
/// - Senhas nunca são armazenadas em texto plano (SHA-256 iterado + salt aleatório via Random.secure).
/// - Proteção contra força bruta (lockout após 5 tentativas inválidas).
/// - Sessão com token e expiração.
class AuthService extends ChangeNotifier {
  AuthService._();
  static final AuthService instance = AuthService._();

  static const _usersKey = 'anipulse_auth_users_v1';
  static const _sessionKey = 'anipulse_auth_session_v1';
  static const _hashRounds = 2500;
  static const _maxFailedAttempts = 5;
  static const _lockoutDuration = Duration(minutes: 2);

  AuthUser? _currentUser;
  bool _loaded = false;
  int _failedAttempts = 0;
  DateTime? _lockedUntil;

  AuthUser? get currentUser => _currentUser;
  bool get isAuthenticated => _currentUser != null;
  bool get isLoaded => _loaded;
  String get activeScopeId => _currentUser?.id ?? 'guest';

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

  static String _generateSalt() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    return base64UrlEncode(bytes);
  }

  static String _hashPassword(String password, String salt) {
    List<int> bytes = utf8.encode('$salt::$password');
    for (var i = 0; i < _hashRounds; i++) {
      bytes = sha256.convert(bytes).bytes;
    }
    return base64UrlEncode(bytes);
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawSession = prefs.getString(_sessionKey);
      if (rawSession != null && rawSession.isNotEmpty) {
        final session = jsonDecode(rawSession) as Map<String, dynamic>;
        final expiresAt = DateTime.tryParse(
          (session['expiresAt'] as String?) ?? '',
        );
        if (expiresAt != null && expiresAt.isAfter(DateTime.now())) {
          final userMap = session['user'] as Map<String, dynamic>?;
          if (userMap != null) {
            _currentUser = AuthUser.fromJson(userMap);
          }
        } else {
          await prefs.remove(_sessionKey);
        }
      }
    } catch (e) {
      debugPrint('Erro ao restaurar sessão: $e');
    } finally {
      _loaded = true;
      notifyListeners();
    }
  }

  Future<Map<String, Map<String, dynamic>>> _loadUsersMap() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_usersKey);
    if (raw == null || raw.isEmpty) return {};
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return decoded.map(
      (k, v) => MapEntry(k, Map<String, dynamic>.from(v as Map)),
    );
  }

  Future<void> _saveUsersMap(Map<String, Map<String, dynamic>> users) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_usersKey, jsonEncode(users));
  }

  Future<void> _persistSession(AuthUser user) async {
    final prefs = await SharedPreferences.getInstance();
    final session = {
      'token': _generateSalt(),
      'expiresAt': DateTime.now().add(const Duration(days: 30)).toIso8601String(),
      'user': user.toJson(),
    };
    await prefs.setString(_sessionKey, jsonEncode(session));
  }

  Future<AuthResult> register({
    required String name,
    required String email,
    required String password,
    String? handle,
  }) async {
    await ensureLoaded();
    final cleanName = name.trim();
    if (cleanName.length < 2) {
      return const AuthResult(
        ok: false,
        error: 'Digite seu nome (mínimo 2 caracteres).',
      );
    }
    final emailErr = validateEmail(email);
    if (emailErr != null) return AuthResult(ok: false, error: emailErr);
    final passErr = validatePassword(password);
    if (passErr != null) return AuthResult(ok: false, error: passErr);

    final normalizedEmail = email.trim().toLowerCase();
    final users = await _loadUsersMap();
    if (users.containsKey(normalizedEmail)) {
      return const AuthResult(
        ok: false,
        error: 'Já existe uma conta cadastrada com este e-mail.',
      );
    }

    final cleanHandle =
        (handle != null && handle.trim().isNotEmpty)
            ? (handle.trim().startsWith('@')
                ? handle.trim().toLowerCase()
                : '@${handle.trim().toLowerCase()}')
            : '@${cleanName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '')}';

    final salt = _generateSalt();
    final hash = _hashPassword(password, salt);
    final user = AuthUser(
      id: 'usr_${DateTime.now().millisecondsSinceEpoch}',
      name: cleanName,
      handle: cleanHandle.length > 1 ? cleanHandle : '@anipulse',
      email: normalizedEmail,
      createdAt: DateTime.now(),
    );

    users[normalizedEmail] = {
      ...user.toJson(),
      'salt': salt,
      'passwordHash': hash,
    };

    await _saveUsersMap(users);
    await _persistSession(user);
    _currentUser = user;
    _failedAttempts = 0;
    _lockedUntil = null;
    notifyListeners();
    return AuthResult(ok: true, user: user);
  }

  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    await ensureLoaded();
    if (_lockedUntil != null && DateTime.now().isBefore(_lockedUntil!)) {
      final secs = _lockedUntil!.difference(DateTime.now()).inSeconds;
      return AuthResult(
        ok: false,
        error: 'Muitas tentativas. Aguarde ${secs}s para tentar novamente.',
      );
    }

    final emailErr = validateEmail(email);
    if (emailErr != null) return AuthResult(ok: false, error: emailErr);
    if (password.isEmpty) {
      return const AuthResult(ok: false, error: 'Informe sua senha.');
    }

    final normalizedEmail = email.trim().toLowerCase();
    final users = await _loadUsersMap();
    final record = users[normalizedEmail];
    if (record == null) {
      _registerFailure();
      return const AuthResult(ok: false, error: 'E-mail ou senha inválidos.');
    }

    final salt = (record['salt'] as String?) ?? '';
    final expectedHash = (record['passwordHash'] as String?) ?? '';
    final actualHash = _hashPassword(password, salt);

    if (!_constantTimeEquals(expectedHash, actualHash)) {
      _registerFailure();
      return const AuthResult(ok: false, error: 'E-mail ou senha inválidos.');
    }

    final user = AuthUser.fromJson(record);
    await _persistSession(user);
    _currentUser = user;
    _failedAttempts = 0;
    _lockedUntil = null;
    notifyListeners();
    return AuthResult(ok: true, user: user);
  }

  void _registerFailure() {
    _failedAttempts++;
    if (_failedAttempts >= _maxFailedAttempts) {
      _lockedUntil = DateTime.now().add(_lockoutDuration);
      _failedAttempts = 0;
    }
  }

  Future<AuthResult> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _currentUser;
    if (user == null) {
      return const AuthResult(ok: false, error: 'Faça login primeiro.');
    }
    final passErr = validatePassword(newPassword);
    if (passErr != null) return AuthResult(ok: false, error: passErr);

    final users = await _loadUsersMap();
    final record = users[user.email];
    if (record == null) {
      return const AuthResult(ok: false, error: 'Conta não encontrada.');
    }

    final oldHash = _hashPassword(currentPassword, (record['salt'] as String?) ?? '');
    if (!_constantTimeEquals((record['passwordHash'] as String?) ?? '', oldHash)) {
      return const AuthResult(ok: false, error: 'Senha atual incorreta.');
    }

    final newSalt = _generateSalt();
    record['salt'] = newSalt;
    record['passwordHash'] = _hashPassword(newPassword, newSalt);
    users[user.email] = record;
    await _saveUsersMap(users);
    return AuthResult(ok: true, user: user);
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_sessionKey);
    _currentUser = null;
    notifyListeners();
  }
}
