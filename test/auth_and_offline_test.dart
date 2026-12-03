import 'dart:async';
import 'package:app/models/anime/anime.dart';
import 'package:app/models/anime_news.dart';
import 'package:app/models/manga/manga.dart';
import 'package:app/services/auth_service.dart';
import 'package:app/services/offline_cache_service.dart';
import 'package:app/services/user_library_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _InMemoryAuthBackend implements AuthBackend {
  final _users = <String, ({AuthUser user, String password})>{};
  final _controller = StreamController<AuthUser?>.broadcast();
  AuthUser? _current;

  @override
  AuthUser? get currentUser => _current;

  @override
  Stream<AuthUser?> get userChanges => _controller.stream;

  @override
  Future<AuthResult> signUp({
    required String name,
    required String handle,
    required String email,
    required String password,
  }) async {
    if (_users.containsKey(email)) {
      return const AuthResult(
        ok: false,
        error: 'Já existe uma conta com este e-mail.',
      );
    }
    final user = AuthUser(
      id: 'uid_${_users.length + 1}',
      name: name,
      handle: handle,
      email: email,
      createdAt: DateTime.now(),
    );
    _users[email] = (user: user, password: password);
    _current = user;
    _controller.add(user);
    return AuthResult(ok: true, user: user);
  }

  @override
  Future<AuthResult> signIn({
    required String email,
    required String password,
  }) async {
    final rec = _users[email];
    if (rec == null || rec.password != password) {
      return const AuthResult(ok: false, error: 'E-mail ou senha inválidos.');
    }
    _current = rec.user;
    _controller.add(_current);
    return AuthResult(ok: true, user: _current);
  }

  @override
  Future<AuthResult> signInWithGoogle() async {
    return const AuthResult(ok: true, redirected: true);
  }

  @override
  Future<AuthResult> sendPasswordReset(String email) async {
    return const AuthResult(ok: true);
  }

  @override
  Future<AuthResult> updatePassword({
    required String email,
    required String currentPassword,
    required String newPassword,
  }) async {
    final rec = _users[email];
    if (rec == null || rec.password != currentPassword) {
      return const AuthResult(ok: false, error: 'Senha atual incorreta.');
    }
    _users[email] = (user: rec.user, password: newPassword);
    return AuthResult(ok: true, user: rec.user);
  }

  @override
  Future<void> signOut() async {
    _current = null;
    _controller.add(null);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'AuthService valida senha forte, autentica, troca senha e inicia Google OAuth',
    () async {
      SharedPreferences.setMockInitialValues({});
      final auth = AuthService.instance;
      auth.useBackend(_InMemoryAuthBackend());

      expect(AuthService.validateEmail('invalido'), isNotNull);
      expect(AuthService.validatePassword('123456'), isNotNull);
      expect(AuthService.validatePassword('SenhaForte123'), isNull);

      final reg = await auth.register(
        name: 'Jorge Bublitz',
        handle: '@jorge',
        email: 'jorge@anipulse.app',
        password: 'SenhaForte123',
      );
      expect(reg.ok, isTrue);
      expect(auth.isAuthenticated, isTrue);
      expect(auth.currentUser?.maskedEmail, 'jo***@anipulse.app');

      final changed = await auth.changePassword(
        currentPassword: 'SenhaForte123',
        newPassword: 'NovaSenha456',
      );
      expect(changed.ok, isTrue);

      await auth.logout();
      expect(auth.isAuthenticated, isFalse);

      final badLogin = await auth.login(
        email: 'jorge@anipulse.app',
        password: 'SenhaForte123',
      );
      expect(badLogin.ok, isFalse);

      final goodLogin = await auth.login(
        email: 'jorge@anipulse.app',
        password: 'NovaSenha456',
      );
      expect(goodLogin.ok, isTrue);
      expect(auth.isAuthenticated, isTrue);

      final google = await auth.loginWithGoogle();
      expect(google.ok, isTrue);
      expect(google.redirected, isTrue);
    },
  );

  test(
    'OfflineCacheService persiste e restaura animes, mangás e notícias',
    () async {
      SharedPreferences.setMockInitialValues({});
      final cache = OfflineCacheService.instance;
      await cache.clearCache();

      final anime = Anime.fromJson({
        'mal_id': 154587,
        'title': 'Sousou no Frieren',
        'images': {'jpg': {'image_url': 'https://example.com/a.jpg'}},
        'score': 9.1,
        'rank': 1,
        'popularity': 5,
        'status': 'FINISHED',
      });
      final manga = Manga.fromJson({
        'mal_id': 30002,
        'title': 'Berserk',
        'images': {'jpg': {'image_url': 'https://example.com/m.jpg'}},
        'score': 9.4,
        'rank': 1,
        'popularity': 3,
        'status': 'PUBLISHING',
        'authors': [{'name': 'Kentaro Miura'}],
      });
      final news = AnimeNews(
        title: 'Nova temporada confirmada',
        summary: 'Resumo da notícia.',
        link: 'https://example.com/n',
        imageUrl: '',
        source: 'JBox',
        publishedAt: '2026-12-03',
      );

      await cache.saveAnimes([anime]);
      await cache.saveMangas([manga]);
      await cache.saveNews([news]);

      final loadedAnimes = await cache.loadAnimes();
      final loadedMangas = await cache.loadMangas();
      final loadedNews = await cache.loadNews();

      expect(loadedAnimes.length, 1);
      expect(loadedAnimes.first.title, 'Sousou no Frieren');
      expect(loadedMangas.length, 1);
      expect(loadedMangas.first.title, 'Berserk');
      expect(loadedNews.length, 1);
      expect(cache.stats.totalItems, 3);
    },
  );

  test(
    'UserLibraryService calcula afinidade via código de comparação',
    () async {
      SharedPreferences.setMockInitialValues({});
      final lib = UserLibraryService.instance;
      await lib.reloadForCurrentUser();

      await lib.upsertEntry(
        LibraryEntry(
          id: 154587,
          mediaType: 'anime',
          title: 'Sousou no Frieren',
          imageUrl: '',
          globalScore: 9.1,
          status: WatchStatus.completed,
          userScore: 9.5,
          updatedAt: DateTime.now(),
        ),
      );

      final code = lib.exportComparisonCode();
      final comparison = lib.compareWithCode(code);
      expect(comparison, isNotNull);
      expect(comparison!.affinityPercent, 100);
      expect(comparison.commonCount, 1);
    },
  );
}
