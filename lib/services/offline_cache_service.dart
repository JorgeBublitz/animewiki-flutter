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
  final DateTime? lastSyncedAt;

  const OfflineCacheStats({
    this.animeCount = 0,
    this.mangaCount = 0,
    this.newsCount = 0,
    this.lastSyncedAt,
  });

  int get totalItems => animeCount + mangaCount + newsCount;
}

/// Serviço Offline-First do AniPulse:
/// - Monitora conectividade em tempo real via connectivity_plus.
/// - Salva snapshots leves de Animes, Mangás e Notícias em SharedPreferences.
/// - Fornece fallback automático quando offline ou quando as APIs falham.
class OfflineCacheService extends ChangeNotifier {
  OfflineCacheService._();
  static final OfflineCacheService instance = OfflineCacheService._();

  static const _animesKey = 'anipulse_offline_animes_v1';
  static const _mangasKey = 'anipulse_offline_mangas_v1';
  static const _newsKey = 'anipulse_offline_news_v1';
  static const _syncAtKey = 'anipulse_offline_synced_at_v1';

  bool _isOffline = false;
  bool _manualOfflinePreview = false;
  bool _initialized = false;
  OfflineCacheStats _stats = const OfflineCacheStats();
  StreamSubscription<List<ConnectivityResult>>? _connSub;

  bool get isOffline => _isOffline || _manualOfflinePreview;
  bool get isManualOffline => _manualOfflinePreview;
  OfflineCacheStats get stats => _stats;

  Future<void> ensureInitialized() async {
    if (_initialized) return;
    _initialized = true;
    await refreshStats();
    try {
      final results = await Connectivity().checkConnectivity();
      _isOffline =
          results.isNotEmpty &&
          results.every((r) => r == ConnectivityResult.none);
      _connSub = Connectivity().onConnectivityChanged.listen((results) {
        final next =
            results.isNotEmpty &&
            results.every((r) => r == ConnectivityResult.none);
        if (next != _isOffline) {
          _isOffline = next;
          notifyListeners();
        }
      });
    } catch (e) {
      debugPrint('Connectivity monitor indisponível: $e');
    }
    notifyListeners();
  }

  void setManualOfflineMode(bool enabled) {
    if (_manualOfflinePreview == enabled) return;
    _manualOfflinePreview = enabled;
    notifyListeners();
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
        lastSyncedAt: syncStr != null ? DateTime.tryParse(syncStr) : null,
      );
      notifyListeners();
    } catch (_) {}
  }

  Future<void> clearCache() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_animesKey);
    await prefs.remove(_mangasKey);
    await prefs.remove(_newsKey);
    await prefs.remove(_syncAtKey);
    await refreshStats();
  }

  @override
  void dispose() {
    _connSub?.cancel();
    super.dispose();
  }
}
