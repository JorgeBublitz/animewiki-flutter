import 'dart:async';
import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/anime/anime.dart';
import '../models/anime_news.dart';
import '../models/manga/manga.dart';

class OfflineCacheStats {
  final int animeCount;
  final int mangaCount;
  final int newsCount;
  final int cachedPagesCount;
  final DateTime? lastSyncedAt;

  const OfflineCacheStats({
    this.animeCount = 0,
    this.mangaCount = 0,
    this.newsCount = 0,
    this.cachedPagesCount = 0,
    this.lastSyncedAt,
  });

  int get totalItems => animeCount + mangaCount + newsCount + cachedPagesCount;
}

/// Serviço Offline-First real (Stale-While-Revalidate + LRU de páginas visitadas):
/// - Monitora conectividade real em tempo real via connectivity_plus.
/// - Dispara callback de reconexão automaticamente para sincronizar pendências com o Supabase.
/// - Salva automaticamente o catálogo (Animes, Mangás, Notícias) e até 80 páginas
///   visitadas (detalhes, personagens, obras, dubladores) em cache LRU local.
class OfflineCacheService extends ChangeNotifier {
  OfflineCacheService._();
  static final OfflineCacheService instance = OfflineCacheService._();

  static const _animesKey = 'anipulse_offline_animes_v1';
  static const _mangasKey = 'anipulse_offline_mangas_v1';
  static const _newsKey = 'anipulse_offline_news_v1';
  static const _syncAtKey = 'anipulse_offline_synced_at_v1';
  static const _pageCacheKey = 'anipulse_offline_pages_lru_v1';
  static const _maxCachedPages = 80;

  bool _isOffline = false;
  bool _initialized = false;
  OfflineCacheStats _stats = const OfflineCacheStats();
  StreamSubscription<List<ConnectivityResult>>? _connSub;
  final List<VoidCallback> _reconnectListeners = [];

  // Cache em memória espelhado em SharedPreferences para leitura instantânea (0ms)
  final Map<String, Map<String, dynamic>> _pageCache = {};

  bool get isOffline => _isOffline;
  OfflineCacheStats get stats => _stats;

  void addReconnectListener(VoidCallback listener) {
    if (!_reconnectListeners.contains(listener)) {
      _reconnectListeners.add(listener);
    }
  }

  Future<void> ensureInitialized() async {
    if (_initialized) return;
    _initialized = true;
    await _loadPageCacheFromDisk();
    await refreshStats();
    try {
      final results = await Connectivity().checkConnectivity();
      _isOffline =
          results.isNotEmpty &&
          results.every((r) => r == ConnectivityResult.none);
      _connSub = Connectivity().onConnectivityChanged.listen((results) {
        final nextOffline =
            results.isNotEmpty &&
            results.every((r) => r == ConnectivityResult.none);
        if (nextOffline != _isOffline) {
          final cameBackOnline = _isOffline && !nextOffline;
          _isOffline = nextOffline;
          notifyListeners();
          if (cameBackOnline) {
            for (final cb in List<VoidCallback>.from(_reconnectListeners)) {
              cb();
            }
          }
        }
      });
    } catch (e) {
      debugPrint('Connectivity monitor indisponível: $e');
    }
    notifyListeners();
  }

  Future<void> _loadPageCacheFromDisk() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_pageCacheKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      _pageCache.clear();
      decoded.forEach((k, v) {
        if (v is Map<String, dynamic>) {
          _pageCache[k] = v;
        }
      });
    } catch (_) {}
  }

  Future<void> _persistPageCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_pageCacheKey, jsonEncode(_pageCache));
    } catch (_) {}
  }

  /// Salva uma resposta JSON (ex.: query GraphQL da AniList) no cache LRU offline.
  Future<void> saveJsonResponse(String key, Map<String, dynamic> data) async {
    try {
      _pageCache.remove(key);
      _pageCache[key] = data;
      while (_pageCache.length > _maxCachedPages) {
        _pageCache.remove(_pageCache.keys.first);
      }
      await _persistPageCache();
      _stats = OfflineCacheStats(
        animeCount: _stats.animeCount,
        mangaCount: _stats.mangaCount,
        newsCount: _stats.newsCount,
        cachedPagesCount: _pageCache.length,
        lastSyncedAt: DateTime.now(),
      );
      notifyListeners();
    } catch (_) {}
  }

  /// Lê resposta JSON do cache offline (retorna null se ainda não visitada).
  Future<Map<String, dynamic>?> loadJsonResponse(String key) async {
    if (_pageCache.isEmpty) {
      await _loadPageCacheFromDisk();
    }
    final hit = _pageCache[key];
    if (hit == null) return null;
    // Atualiza ordem LRU
    _pageCache.remove(key);
    _pageCache[key] = hit;
    return hit;
  }

  Future<void> saveAnimes(List<Anime> animes) async {
    if (animes.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload =
          animes
              .take(40)
              .map(
                (a) => {
                  'mal_id': a.malId,
                  'url': a.url,
                  'title': a.title,
                  'images': {'jpg': {'image_url': a.images.jpg.imageUrl}},
                  'type': a.type,
                  'episodes': a.episodes,
                  'status': a.status,
                  'airing': a.airing,
                  'rating': a.rating,
                  'score': a.score,
                  'rank': a.rank,
                  'popularity': a.popularity,
                  'synopsis': a.synopsis,
                  'season': a.season,
                  'year': a.year,
                  'genres':
                      a.genres
                          .map((g) => {'mal_id': g.malId, 'name': g.name})
                          .toList(),
                },
              )
              .toList();
      await prefs.setString(_animesKey, jsonEncode(payload));
      await prefs.setString(_syncAtKey, DateTime.now().toIso8601String());
      await refreshStats();
    } catch (e) {
      debugPrint('Erro ao salvar cache offline de animes: $e');
    }
  }

  Future<List<Anime>> loadAnimes() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_animesKey);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map((e) => Anime.fromJson(e))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveMangas(List<Manga> mangas) async {
    if (mangas.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload =
          mangas
              .take(40)
              .map(
                (m) => {
                  'mal_id': m.malId,
                  'url': m.url,
                  'title': m.title,
                  'images': {'jpg': {'image_url': m.images.jpg.imageUrl}},
                  'type': m.type,
                  'chapters': m.chapters,
                  'volumes': m.volumes,
                  'status': m.status,
                  'publishing': m.publishing,
                  'score': m.score,
                  'rank': m.rank,
                  'popularity': m.popularity,
                  'synopsis': m.synopsis,
                  'authors': [{'name': m.author}],
                  'genres':
                      m.genres
                          .map((g) => {'mal_id': g.malId, 'name': g.name})
                          .toList(),
                },
              )
              .toList();
      await prefs.setString(_mangasKey, jsonEncode(payload));
      await prefs.setString(_syncAtKey, DateTime.now().toIso8601String());
      await refreshStats();
    } catch (e) {
      debugPrint('Erro ao salvar cache offline de mangás: $e');
    }
  }

  Future<List<Manga>> loadMangas() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_mangasKey);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map((e) => Manga.fromJson(e))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveNews(List<AnimeNews> news) async {
    if (news.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload =
          news
              .take(25)
              .map(
                (n) => {
                  'title': n.title,
                  'summary': n.summary,
                  'link': n.link,
                  'imageUrl': n.imageUrl,
                  'source': n.source,
                  'publishedAt': n.publishedAt,
                },
              )
              .toList();
      await prefs.setString(_newsKey, jsonEncode(payload));
      await prefs.setString(_syncAtKey, DateTime.now().toIso8601String());
      await refreshStats();
    } catch (e) {
      debugPrint('Erro ao salvar cache offline de notícias: $e');
    }
  }

  Future<List<AnimeNews>> loadNews() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_newsKey);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(
            (n) => AnimeNews(
              title: (n['title'] as String?) ?? '',
              summary: (n['summary'] as String?) ?? '',
              link: (n['link'] as String?) ?? '',
              imageUrl: (n['imageUrl'] as String?) ?? '',
              source: (n['source'] as String?) ?? '',
              publishedAt: (n['publishedAt'] as String?) ?? '',
            ),
          )
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> refreshStats() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      int countList(String key) {
        final raw = prefs.getString(key);
        if (raw == null || raw.isEmpty) return 0;
        final decoded = jsonDecode(raw);
        return decoded is List ? decoded.length : 0;
      }

      final syncStr = prefs.getString(_syncAtKey);
      _stats = OfflineCacheStats(
        animeCount: countList(_animesKey),
        mangaCount: countList(_mangasKey),
        newsCount: countList(_newsKey),
        cachedPagesCount: _pageCache.length,
        lastSyncedAt: syncStr != null ? DateTime.tryParse(syncStr) : null,
      );
      notifyListeners();
    } catch (_) {}
  }

  Future<void> clearCache() async {
    final prefs = await SharedPreferences.getInstance();
    _pageCache.clear();
    await prefs.remove(_animesKey);
    await prefs.remove(_mangasKey);
    await prefs.remove(_newsKey);
    await prefs.remove(_pageCacheKey);
    await prefs.remove(_syncAtKey);
    await refreshStats();
  }

  @override
  void dispose() {
    _connSub?.cancel();
    super.dispose();
  }
}
