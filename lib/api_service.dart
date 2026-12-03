import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'services/offline_cache_service.dart';
import 'models/anime/anime.dart';
import 'models/anime/anime_person.dart';
import 'models/anime/genre_anime.dart';
import 'models/anime_news.dart';
import 'models/character.dart';
import 'models/dublagem/voice.dart';
import 'models/dublagem/voice_actor.dart';
import 'models/dublagem/voice_actor_detail.dart';
import 'models/image.dart';
import 'models/manga/genre_manga.dart';
import 'models/manga/manga.dart';
import 'models/manga/manga_person.dart';
import 'models/person.dart';

class ApiService {
  static const _baseUrl = "https://api.jikan.moe/v4";
  static const _aniListUrl = "https://graphql.anilist.co";
  static const _jikanTimeout = Duration(seconds: 4);
  static const _aniListTimeout = Duration(seconds: 10);
  static const _circuitBreakerDuration = Duration(minutes: 5);

  /// Quando a Jikan API está fora do ar, lenta ou bloqueada na rede,
  /// evitamos esperar timeout a cada tela usando um circuit breaker curto
  /// e delegando automaticamente para a AniList GraphQL API.
  static DateTime? _jikanUnavailableUntil;

  static bool get _isJikanCircuitOpen {
    final until = _jikanUnavailableUntil;
    return until != null && DateTime.now().isBefore(until);
  }

  static void _markJikanUnavailable() {
    _jikanUnavailableUntil = DateTime.now().add(_circuitBreakerDuration);
  }

  // A Jikan é uma API não-oficial (scraping do MyAnimeList) e pode devolver
  // 429 (rate limit), 5xx ou timeout. Tentamos com timeout curto e, em caso
  // de indisponibilidade, acionamos o fallback automático para AniList.
  static Future<http.Response> _getWithRetry(
    Uri url, {
    int maxRetries = 1,
  }) async {
    if (_isJikanCircuitOpen) {
      throw TimeoutException('Jikan API temporariamente indisponível');
    }

    var attempt = 0;
    while (true) {
      try {
        final response = await http.get(url).timeout(_jikanTimeout);
        final isRetryable =
            response.statusCode == 429 ||
            (response.statusCode >= 500 && response.statusCode < 600);
        if (!isRetryable || attempt >= maxRetries) {
          if (isRetryable) _markJikanUnavailable();
          return response;
        }
      } on TimeoutException {
        if (attempt >= maxRetries) {
          _markJikanUnavailable();
          rethrow;
        }
      } catch (_) {
        if (attempt >= maxRetries) {
          _markJikanUnavailable();
          rethrow;
        }
      }
      attempt++;
      await Future.delayed(Duration(milliseconds: 400 * attempt));
    }
  }

  static Future<Map<String, dynamic>> _aniListQuery(
    String query,
    Map<String, dynamic> variables,
  ) async {
    final cache = OfflineCacheService.instance;
    final cacheKey = 'gql_${query.trim().hashCode}_${jsonEncode(variables)}';

    if (cache.isOffline) {
      final cached = await cache.loadJsonResponse(cacheKey);
      if (cached != null) return cached;
      throw Exception('Sem conexão e esta página ainda não foi salva offline.');
    }

    try {
      final response = await http
          .post(
            Uri.parse(_aniListUrl),
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({'query': query, 'variables': variables}),
          )
          .timeout(_aniListTimeout);

      if (response.statusCode != 200) {
        throw Exception('AniList HTTP ${response.statusCode}');
      }

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final data = decoded['data'];
      if (data is! Map<String, dynamic>) {
        throw Exception('Resposta inválida da AniList API');
      }
      unawaited(cache.saveJsonResponse(cacheKey, data));
      return data;
    } catch (_) {
      final cached = await cache.loadJsonResponse(cacheKey);
      if (cached != null) return cached;
      rethrow;
    }
  }

  static Future<T> _withAniListFallback<T>(
    Future<T> Function() jikanCall,
    Future<T> Function() aniListCall,
  ) async {
    if (!OfflineCacheService.instance.isOffline && !_isJikanCircuitOpen) {
      try {
        return await jikanCall();
      } catch (_) {
        _markJikanUnavailable();
      }
    }
    return aniListCall();
  }

  // Método genérico para buscar dados na Jikan
  static Future<List<Map<String, dynamic>>> _getListData(
    String endpoint,
  ) async {
    final response = await _getWithRetry(Uri.parse("$_baseUrl/$endpoint"));
    if (response.statusCode == 200) {
      final jsonData = jsonDecode(response.body) as Map<String, dynamic>;
      return List<Map<String, dynamic>>.from(jsonData['data'] as List);
    }
    throw Exception("Erro ${response.statusCode}: ${response.reasonPhrase}");
  }

  // Método genérico para buscar um único item na Jikan
  static Future<Map<String, dynamic>> _getSingleData(String endpoint) async {
    final response = await _getWithRetry(Uri.parse("$_baseUrl/$endpoint"));
    if (response.statusCode == 200) {
      final jsonData = jsonDecode(response.body) as Map<String, dynamic>;
      return Map<String, dynamic>.from(jsonData['data'] as Map);
    }
    throw Exception("Erro ${response.statusCode}: ${response.reasonPhrase}");
  }

  // ── AniList GraphQL Queries ───────────────────────────────────────────────

  static const _aniListPageQuery = r'''
    query ($page: Int, $perPage: Int, $type: MediaType, $search: String, $isAdult: Boolean) {
      Page(page: $page, perPage: $perPage) {
        pageInfo { lastPage }
        media(type: $type, search: $search, isAdult: $isAdult, sort: SCORE_DESC) {
          id
          siteUrl
          title { romaji english native }
          synonyms
          format
          source
          episodes
          chapters
          volumes
          status
          averageScore
          popularity
          favourites
          description(asHtml: false)
          season
          seasonYear
          genres
          isAdult
          coverImage { extraLarge large medium }
          staff(perPage: 3) { nodes { name { full } } }
        }
      }
    }
  ''';

  static const _aniListMediaDetailQuery = r'''
    query ($id: Int, $type: MediaType) {
      Media(id: $id, type: $type) {
        id
        siteUrl
        title { romaji english native }
        synonyms
        format
        source
        episodes
        chapters
        volumes
        status
        averageScore
        popularity
        favourites
        description(asHtml: false)
        season
        seasonYear
        genres
        isAdult
        coverImage { extraLarge large medium }
        staff(perPage: 3) { nodes { name { full } } }
      }
    }
  ''';

  static const _aniListCharactersQuery = r'''
    query ($id: Int, $type: MediaType) {
      Media(id: $id, type: $type) {
        characters(sort: [ROLE, FAVOURITES_DESC], perPage: 25) {
          edges {
            role
            node {
              id
              siteUrl
              name { full native alternative }
              image { large medium }
              favourites
              description(asHtml: false)
            }
            voiceActors {
              id
              siteUrl
              name { full }
              languageV2
              image { large medium }
            }
          }
        }
      }
    }
  ''';

  static const _aniListCharacterDetailQuery = r'''
    query ($id: Int) {
      Character(id: $id) {
        id
        siteUrl
        name { full native alternative }
        image { large medium }
        favourites
        description(asHtml: false)
        media(type: ANIME, perPage: 10, sort: POPULARITY_DESC) {
          edges {
            node { id }
            voiceActors {
              id
              siteUrl
              name { full }
              languageV2
              image { large medium }
            }
          }
        }
      }
    }
  ''';

  static const _aniListStaffDetailQuery = r'''
    query ($id: Int) {
      Staff(id: $id) {
        id
        siteUrl
        name { full native }
        languageV2
        image { large medium }
        description(asHtml: false)
        homeTown
        dateOfBirth { year month day }
        favourites
        characterMedia(perPage: 20, sort: POPULARITY_DESC) {
          edges {
            characterRole
            node {
              id
              title { romaji english }
              coverImage { large medium }
            }
            characters {
              id
              siteUrl
              name { full native alternative }
              image { large medium }
              favourites
              description(asHtml: false)
            }
          }
        }
      }
    }
  ''';

  // ── Mappers AniList -> Modelos existentes ─────────────────────────────────

  static String? _cleanDescription(dynamic raw) {
    if (raw is! String || raw.trim().isEmpty) return null;
    return raw
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<[^>]+>'), '')
        .replaceAllMapped(RegExp(r'\[([^\]]+)\]\([^)]+\)'), (m) => m.group(1) ?? '')
        .replaceAll(RegExp(r'~!|!~'), '')
        .replaceAll(RegExp(r'__|~~|\*\*|_'), '')
        .replaceAll('&quot;', '"')
        .replaceAll('&amp;', '&')
        .replaceAll('&#039;', "'")
        .trim();
  }

  static Images _imagesFromAniList(Map<String, dynamic>? cover) {
    final large = cover?['extraLarge'] as String? ?? cover?['large'] as String? ?? '';
    final medium = cover?['medium'] as String?;
    return Images(
      jpg: Image(
        imageUrl: large.isNotEmpty ? large : (medium ?? ''),
        smallImageUrl: medium,
        largeImageUrl: large.isNotEmpty ? large : null,
      ),
    );
  }

  static Anime animeFromAniList(Map<String, dynamic> media, {int rank = 0}) {
    final titleObj = media['title'] as Map<String, dynamic>? ?? {};
    final genresList = (media['genres'] as List? ?? [])
        .asMap()
        .entries
        .map((e) => GenreAnime(malId: e.key + 1, name: e.value.toString()))
        .toList();
    final avgScore = media['averageScore'] as num?;
    final status = (media['status'] as String? ?? '').toUpperCase();
    final isAdult = media['isAdult'] == true;
    return Anime(
      malId: media['id'] as int? ?? 0,
      url: media['siteUrl'] as String? ?? '',
      images: _imagesFromAniList(media['coverImage'] as Map<String, dynamic>?),
      title:
          (titleObj['romaji'] as String?) ??
          (titleObj['english'] as String?) ??
          (titleObj['native'] as String?) ??
          '',
      genres: genresList,
      titleEnglish: titleObj['english'] as String?,
      titleJapanese: titleObj['native'] as String?,
      titleSynonyms: List<String>.from(media['synonyms'] as List? ?? const []),
      type: media['format'] as String? ?? '',
      source: media['source'] as String? ?? '',
      episodes: media['episodes'] as int?,
      status: status,
      airing: status == 'RELEASING',
      score: avgScore != null ? avgScore.toDouble() / 10.0 : 0.0,
      rating: isAdult ? 'Rx - Hentai' : 'PG-13',
      rank: rank,
      popularity: media['popularity'] as int? ?? 0,
      favorites: media['favourites'] as int? ?? 0,
      synopsis: _cleanDescription(media['description']),
      background: null,
      season: (media['season'] as String?)?.toLowerCase(),
      year: media['seasonYear'] as int?,
    );
  }

  static Manga mangaFromAniList(Map<String, dynamic> media, {int rank = 0}) {
    final titleObj = media['title'] as Map<String, dynamic>? ?? {};
    final genresList = (media['genres'] as List? ?? [])
        .asMap()
        .entries
        .map((e) => GenreManga(malId: e.key + 1, name: e.value.toString()))
        .toList();
    final staffNodes =
        ((media['staff'] as Map<String, dynamic>?)?['nodes'] as List? ?? []);
    final authors = staffNodes
        .whereType<Map<String, dynamic>>()
        .map((n) => (n['name'] as Map<String, dynamic>?)?['full'] as String? ?? '')
        .where((name) => name.isNotEmpty)
        .join(', ');
    final avgScore = media['averageScore'] as num?;
    final status = (media['status'] as String? ?? '').toUpperCase();
    return Manga(
      malId: media['id'] as int? ?? 0,
      url: media['siteUrl'] as String? ?? '',
      images: _imagesFromAniList(media['coverImage'] as Map<String, dynamic>?),
      title:
          (titleObj['romaji'] as String?) ??
          (titleObj['english'] as String?) ??
          (titleObj['native'] as String?) ??
          '',
      author: authors.isNotEmpty ? authors : 'Autor desconhecido',
      genres: genresList,
      titleEnglish: titleObj['english'] as String?,
      titleJapanese: titleObj['native'] as String?,
      titleSynonyms: List<String>.from(media['synonyms'] as List? ?? const []),
      type: media['format'] as String? ?? 'Manga',
      chapters: media['chapters'] as int?,
      volumes: media['volumes'] as int?,
      status: status,
      publishing: status == 'RELEASING',
      score: avgScore != null ? avgScore.toDouble() / 10.0 : 0.0,
      scoredBy: media['popularity'] as int? ?? 0,
      rank: rank,
      popularity: media['popularity'] as int? ?? 0,
      members: media['popularity'] as int? ?? 0,
      favorites: media['favourites'] as int? ?? 0,
      synopsis: _cleanDescription(media['description']),
      background: null,
    );
  }

  static Character characterFromAniList(Map<String, dynamic> node) {
    final nameObj = node['name'] as Map<String, dynamic>? ?? {};
    final imageObj = node['image'] as Map<String, dynamic>?;
    return Character(
      malId: node['id'] as int? ?? 0,
      url: node['siteUrl'] as String? ?? '',
      images: _imagesFromAniList(imageObj),
      name: nameObj['full'] as String? ?? '',
      kanjiName: nameObj['native'] as String? ?? '',
      bio: _cleanDescription(node['description']) ?? '',
      favorite: node['favourites'] as int? ?? 0,
      nicknames: List<String>.from(nameObj['alternative'] as List? ?? const []),
    );
  }

  static Person _personFromAniListActor(Map<String, dynamic> actor) {
    final nameObj = actor['name'] as Map<String, dynamic>? ?? {};
    final imageObj = actor['image'] as Map<String, dynamic>?;
    return Person(
      malId: actor['id'] as int? ?? 0,
      url: actor['siteUrl'] as String? ?? '',
      images: _imagesFromAniList(imageObj),
      name: nameObj['full'] as String? ?? '',
    );
  }

  static String _mapRole(dynamic rawRole) {
    final upper = (rawRole as String? ?? '').toUpperCase();
    if (upper == 'MAIN') return 'Main';
    if (upper == 'SUPPORTING') return 'Supporting';
    return rawRole?.toString() ?? '';
  }

  // ── Métodos Públicos ──────────────────────────────────────────────────────

  static Future<List<Anime>> topAnimes({int limit = 10}) async {
    return _withAniListFallback(
      () async {
        final data = await _getListData("top/anime?limit=$limit");
        return data.map((json) => Anime.fromJson(json)).toList();
      },
      () async {
        final data = await _aniListQuery(_aniListPageQuery, {
          'page': 1,
          'perPage': limit,
          'type': 'ANIME',
          'isAdult': false,
        });
        final mediaList =
            ((data['Page'] as Map<String, dynamic>)['media'] as List? ?? []);
        return mediaList
            .asMap()
            .entries
            .map(
              (e) => animeFromAniList(
                e.value as Map<String, dynamic>,
                rank: e.key + 1,
              ),
            )
            .toList();
      },
    );
  }

  static Future<Map<String, dynamic>> fetchAnimes({
    required int page,
    int limit = 24,
    String query = '',
    bool sfw = true,
  }) async {
    return _withAniListFallback(
      () async {
        final url = Uri.parse(
          '$_baseUrl/anime?page=$page&limit=$limit&q=${Uri.encodeQueryComponent(query)}&sfw=$sfw',
        );
        final response = await _getWithRetry(url);
        if (response.statusCode == 200) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          final pagination = data['pagination'] as Map<String, dynamic>? ?? {};
          final items = data['data'] as List;
          final animes = items
              .map((e) => Anime.fromJson(e as Map<String, dynamic>))
              .toList();
          return {
            'animes': animes,
            'totalPages': pagination['last_visible_page'] ?? 1,
          };
        }
        throw Exception('Erro na requisição: ${response.statusCode}');
      },
      () async {
        final variables = <String, dynamic>{
          'page': page,
          'perPage': limit,
          'type': 'ANIME',
          if (sfw) 'isAdult': false,
          if (query.trim().isNotEmpty) 'search': query.trim(),
        };
        final data = await _aniListQuery(_aniListPageQuery, variables);
        final pageObj = data['Page'] as Map<String, dynamic>;
        final pageInfo = pageObj['pageInfo'] as Map<String, dynamic>? ?? {};
        final mediaList = pageObj['media'] as List? ?? [];
        final animes = mediaList
            .asMap()
            .entries
            .map(
              (e) => animeFromAniList(
                e.value as Map<String, dynamic>,
                rank: (page - 1) * limit + e.key + 1,
              ),
            )
            .toList();
        return {
          'animes': animes,
          'totalPages': (pageInfo['lastPage'] as int? ?? 1).clamp(1, 500),
        };
      },
    );
  }

  static Future<Map<String, dynamic>> fetchMangas({
    required int page,
    int limit = 24,
    String query = '',
    bool sfw = true,
  }) async {
    return _withAniListFallback(
      () async {
        final url = Uri.parse(
          '$_baseUrl/manga?page=$page&limit=$limit&q=${Uri.encodeQueryComponent(query)}&sfw=$sfw',
        );
        final response = await _getWithRetry(url);
        if (response.statusCode == 200) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          final pagination = data['pagination'] as Map<String, dynamic>? ?? {};
          final items = data['data'] as List;
          final mangas = items
              .map((e) => Manga.fromJson(e as Map<String, dynamic>))
              .toList();
          return {
            'mangas': mangas,
            'totalPages': pagination['last_visible_page'] ?? 1,
          };
        }
        throw Exception('Erro na requisição: ${response.statusCode}');
      },
      () async {
        final variables = <String, dynamic>{
          'page': page,
          'perPage': limit,
          'type': 'MANGA',
          if (sfw) 'isAdult': false,
          if (query.trim().isNotEmpty) 'search': query.trim(),
        };
        final data = await _aniListQuery(_aniListPageQuery, variables);
        final pageObj = data['Page'] as Map<String, dynamic>;
        final pageInfo = pageObj['pageInfo'] as Map<String, dynamic>? ?? {};
        final mediaList = pageObj['media'] as List? ?? [];
        final mangas = mediaList
            .asMap()
            .entries
            .map(
              (e) => mangaFromAniList(
                e.value as Map<String, dynamic>,
                rank: (page - 1) * limit + e.key + 1,
              ),
            )
            .toList();
        return {
          'mangas': mangas,
          'totalPages': (pageInfo['lastPage'] as int? ?? 1).clamp(1, 500),
        };
      },
    );
  }

  static Future<List<Manga>> topMangas({int limit = 10}) async {
    return _withAniListFallback(
      () async {
        final data = await _getListData("top/manga?limit=$limit");
        return data.map((json) => Manga.fromJson(json)).toList();
      },
      () async {
        final data = await _aniListQuery(_aniListPageQuery, {
          'page': 1,
          'perPage': limit,
          'type': 'MANGA',
          'isAdult': false,
        });
        final mediaList =
            ((data['Page'] as Map<String, dynamic>)['media'] as List? ?? []);
        return mediaList
            .asMap()
            .entries
            .map(
              (e) => mangaFromAniList(
                e.value as Map<String, dynamic>,
                rank: e.key + 1,
              ),
            )
            .toList();
      },
    );
  }

  static Future<Anime> detalhesAnime(int animeId) async {
    return _withAniListFallback(
      () async {
        final data = await _getSingleData("anime/$animeId/full");
        return Anime.fromJson(data);
      },
      () async {
        final data = await _aniListQuery(_aniListMediaDetailQuery, {
          'id': animeId,
          'type': 'ANIME',
        });
        return animeFromAniList(data['Media'] as Map<String, dynamic>);
      },
    );
  }

  static Future<Manga> detalhesManga(int mangaId) async {
    return _withAniListFallback(
      () async {
        final data = await _getSingleData("manga/$mangaId/full");
        return Manga.fromJson(data);
      },
      () async {
        final data = await _aniListQuery(_aniListMediaDetailQuery, {
          'id': mangaId,
          'type': 'MANGA',
        });
        return mangaFromAniList(data['Media'] as Map<String, dynamic>);
      },
    );
  }

  static Future<Character> detalhesPersonagem(int characterId) async {
    return _withAniListFallback(
      () async {
        final data = await _getSingleData("characters/$characterId");
        return Character.fromJson(data);
      },
      () async {
        final data = await _aniListQuery(_aniListCharacterDetailQuery, {
          'id': characterId,
        });
        return characterFromAniList(data['Character'] as Map<String, dynamic>);
      },
    );
  }

  static int _voiceLanguagePriority(String lang) {
    final l = lang.toLowerCase();
    if (l.contains('portuguese')) return 0; // PT-BR primeiro!
    if (l.contains('japanese')) return 1; // Original em segundo!
    if (l.contains('english')) return 2;
    if (l.contains('spanish')) return 3;
    return 4;
  }

  static Future<(Character, List<Voice>)> detalhesPersonagemComVozes(
    int characterId,
  ) async {
    final result = await _withAniListFallback(
      () async {
        final data = await _getSingleData("characters/$characterId/full");
        final character = Character.fromJson(data);
        final voices = (data['voices'] as List? ?? [])
            .map((json) => Voice.fromJson(json as Map<String, dynamic>))
            .toList();
        return (character, voices);
      },
      () async {
        final data = await _aniListQuery(_aniListCharacterDetailQuery, {
          'id': characterId,
        });
        final charJson = data['Character'] as Map<String, dynamic>;
        final character = characterFromAniList(charJson);
        final seen = <String>{};
        final voices = <Voice>[];
        final mediaEdges =
            ((charJson['media'] as Map<String, dynamic>?)?['edges'] as List? ??
                []);
        for (final edge in mediaEdges.whereType<Map<String, dynamic>>()) {
          final actors = edge['voiceActors'] as List? ?? [];
          for (final actor in actors.whereType<Map<String, dynamic>>()) {
            final lang = actor['languageV2'] as String? ?? '';
            final id = actor['id'];
            final key = '$id::$lang';
            if (seen.add(key)) {
              voices.add(
                Voice(
                  language: lang,
                  person: _personFromAniListActor(actor),
                ),
              );
            }
          }
        }
        return (character, voices);
      },
    );
    final sortedVoices = List<Voice>.from(result.$2)
      ..sort(
        (a, b) => _voiceLanguagePriority(
          a.language,
        ).compareTo(_voiceLanguagePriority(b.language)),
      );
    return (result.$1, sortedVoices);
  }

  /// Detalhes completos de um dublador (bio, idioma, cidade natal, aniversário)
  /// e os personagens que ele dublou (via AniList Staff GraphQL).
  static Future<VoiceActorDetail> detalhesDublador(int staffId) async {
    final data = await _aniListQuery(_aniListStaffDetailQuery, {'id': staffId});
    final staff = data['Staff'] as Map<String, dynamic>?;
    if (staff == null) {
      throw Exception('Dublador não encontrado.');
    }

    final nameObj = staff['name'] as Map<String, dynamic>? ?? {};
    final dob = staff['dateOfBirth'] as Map<String, dynamic>?;
    String? formattedDob;
    if (dob != null && dob['day'] != null && dob['month'] != null) {
      final d = dob['day'].toString().padLeft(2, '0');
      final m = dob['month'].toString().padLeft(2, '0');
      final y = dob['year'];
      formattedDob = y != null ? '$d/$m/$y' : '$d/$m';
    }

    final seenCharIds = <int>{};
    final roles = <VoicedCharacterRole>[];
    final edges =
        ((staff['characterMedia'] as Map<String, dynamic>?)?['edges']
            as List? ??
        []);
    for (final edge in edges.whereType<Map<String, dynamic>>()) {
      final media = edge['node'] as Map<String, dynamic>? ?? {};
      final titleObj = media['title'] as Map<String, dynamic>? ?? {};
      final animeTitle =
          (titleObj['romaji'] as String?) ??
          (titleObj['english'] as String?) ??
          '';
      final coverObj = media['coverImage'] as Map<String, dynamic>? ?? {};
      final coverUrl =
          (coverObj['large'] as String?) ?? (coverObj['medium'] as String?) ?? '';
      final role = _mapRole(edge['characterRole']);
      final chars = edge['characters'] as List? ?? [];
      for (final ch in chars.whereType<Map<String, dynamic>>()) {
        final character = characterFromAniList(ch);
        if (character.malId != 0 && seenCharIds.add(character.malId)) {
          roles.add(
            VoicedCharacterRole(
              character: character,
              animeTitle: animeTitle,
              role: role,
              animeCoverUrl: coverUrl,
            ),
          );
        }
      }
    }

    return VoiceActorDetail(
      id: staff['id'] as int? ?? staffId,
      name: nameObj['full'] as String? ?? '',
      nativeName: nameObj['native'] as String?,
      language: staff['languageV2'] as String? ?? '',
      images: _imagesFromAniList(staff['image'] as Map<String, dynamic>?),
      bio: _cleanDescription(staff['description']),
      homeTown: staff['homeTown'] as String?,
      birthDate: formattedDob,
      favorites: staff['favourites'] as int? ?? 0,
      url: staff['siteUrl'] as String? ?? '',
      characters: roles,
    );
  }

  /// Busca notícias recentes de anime (feeds PT-BR JBox / IntoxiAnime com
  /// fallback para Anime News Network via RSS-to-JSON).
  static Future<List<AnimeNews>> buscarNoticiasAnime() async {
    const feeds = [
      ('JBox', 'https://www.jbox.com.br/feed/'),
      ('IntoxiAnime', 'https://www.intoxianime.com/feed/'),
      ('Anime News Network', 'https://www.animenewsnetwork.com/all/rss.xml'),
    ];

    for (final (source, rssUrl) in feeds) {
      try {
        final uri = Uri.parse(
          'https://api.rss2json.com/v1/api.json?rss_url=${Uri.encodeQueryComponent(rssUrl)}',
        );
        final response = await http.get(uri).timeout(const Duration(seconds: 8));
        if (response.statusCode != 200) continue;

        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        final items = decoded['items'] as List? ?? [];
        if (items.isEmpty) continue;

        return items.whereType<Map<String, dynamic>>().map((item) {
          final rawDesc =
              (item['description'] as String?) ??
              (item['content'] as String?) ??
              '';
          var thumb = (item['thumbnail'] as String?) ?? '';
          if (thumb.isEmpty) {
            final enclosure = item['enclosure'];
            if (enclosure is Map && enclosure['link'] is String) {
              thumb = enclosure['link'] as String;
            }
          }
          if (thumb.isEmpty) {
            final imgMatch = RegExp(
              r'<img[^>]+src="([^"]+)"',
              caseSensitive: false,
            ).firstMatch((item['content'] as String?) ?? rawDesc);
            if (imgMatch != null) thumb = imgMatch.group(1) ?? '';
          }
          final cleanSummary = _cleanDescription(rawDesc) ?? '';
          return AnimeNews(
            title: _cleanDescription(item['title']) ?? '',
            summary:
                cleanSummary.length > 180
                    ? '${cleanSummary.substring(0, 177)}...'
                    : cleanSummary,
            link: (item['link'] as String?) ?? '',
            imageUrl: thumb,
            source: source,
            publishedAt: (item['pubDate'] as String?) ?? '',
          );
        }).toList();
      } catch (_) {
        continue;
      }
    }
    return const [];
  }

  static Future<List<AnimePerson>> buscarTodosPersonagens(int animeId) async {
    return _withAniListFallback(
      () async {
        final data = await _getListData("anime/$animeId/characters");
        return data.map((json) => AnimePerson.fromJson(json)).toList();
      },
      () async {
        final data = await _aniListQuery(_aniListCharactersQuery, {
          'id': animeId,
          'type': 'ANIME',
        });
        final edges =
            (((data['Media'] as Map<String, dynamic>?)?['characters']
                    as Map<String, dynamic>?)?['edges']
                as List? ??
            []);
        return edges.whereType<Map<String, dynamic>>().map((edge) {
          final node = edge['node'] as Map<String, dynamic>? ?? {};
          final actors = (edge['voiceActors'] as List? ?? [])
              .whereType<Map<String, dynamic>>()
              .map(
                (actor) => VoiceActor(
                  person: _personFromAniListActor(actor),
                  language: actor['languageV2'] as String? ?? '',
                ),
              )
              .toList();
          return AnimePerson(
            character: characterFromAniList(node),
            role: _mapRole(edge['role']),
            favorites: node['favourites'] as int? ?? 0,
            voiceActors: actors,
          );
        }).toList();
      },
    );
  }

  static Future<List<AnimePerson>> buscarPersonagens(int animeId) async {
    final all = await buscarTodosPersonagens(animeId);
    final mains = all.where((p) => p.role == "Main").toList();
    return mains.isNotEmpty ? mains : all.take(10).toList();
  }

  static Future<List<MangaPerson>> buscarTodosPersonagensM(int mangaId) async {
    return _withAniListFallback(
      () async {
        final data = await _getListData("manga/$mangaId/characters");
        return data.map((json) => MangaPerson.fromJson(json)).toList();
      },
      () async {
        final data = await _aniListQuery(_aniListCharactersQuery, {
          'id': mangaId,
          'type': 'MANGA',
        });
        final edges =
            (((data['Media'] as Map<String, dynamic>?)?['characters']
                    as Map<String, dynamic>?)?['edges']
                as List? ??
            []);
        return edges.whereType<Map<String, dynamic>>().map((edge) {
          final node = edge['node'] as Map<String, dynamic>? ?? {};
          return MangaPerson(
            character: characterFromAniList(node),
            role: _mapRole(edge['role']),
            favorites: node['favourites'] as int? ?? 0,
          );
        }).toList();
      },
    );
  }

  static Future<List<MangaPerson>> buscarPersonagensM(int mangaId) async {
    final all = await buscarTodosPersonagensM(mangaId);
    final mains = all.where((p) => p.role == "Main").toList();
    return mains.isNotEmpty ? mains : all.take(10).toList();
  }

  static const _aniListCharacterGalleryQuery = r'''
    query ($id: Int) {
      Character(id: $id) {
        id
        name { full }
        image { large medium }
        media(perPage: 10, sort: POPULARITY_DESC) {
          edges {
            node {
              id
              title { romaji english }
              bannerImage
              coverImage { extraLarge large }
            }
          }
        }
      }
    }
  ''';

  /// Retorna uma galeria de imagens de alta resolução do personagem e das
  /// obras em que ele aparece (retrato + capas/banners dos animes e mangás).
  static Future<List<({String title, String imageUrl})>>
  buscarGaleriaPersonagem(int characterId) async {
    try {
      final data = await _aniListQuery(_aniListCharacterGalleryQuery, {
        'id': characterId,
      });
      final ch = data['Character'] as Map<String, dynamic>?;
      if (ch == null) return const [];
      final seen = <String>{};
      final items = <({String title, String imageUrl})>[];

      final name =
          ((ch['name'] as Map<String, dynamic>?)?['full'] as String?) ?? '';
      final portrait =
          ((ch['image'] as Map<String, dynamic>?)?['large'] as String?) ?? '';
      if (portrait.isNotEmpty && seen.add(portrait)) {
        items.add((title: '$name (Retrato)', imageUrl: portrait));
      }

      final edges =
          ((ch['media'] as Map<String, dynamic>?)?['edges'] as List? ?? []);
      for (final edge in edges.whereType<Map<String, dynamic>>()) {
        final node = edge['node'] as Map<String, dynamic>? ?? {};
        final titleObj = node['title'] as Map<String, dynamic>? ?? {};
        final title =
            (titleObj['romaji'] as String?) ??
            (titleObj['english'] as String?) ??
            '';
        final banner = node['bannerImage'] as String? ?? '';
        final coverObj = node['coverImage'] as Map<String, dynamic>? ?? {};
        final cover =
            (coverObj['extraLarge'] as String?) ??
            (coverObj['large'] as String?) ??
            '';
        if (banner.isNotEmpty && seen.add(banner)) {
          items.add((title: title, imageUrl: banner));
        }
        if (cover.isNotEmpty && seen.add(cover)) {
          items.add((title: title, imageUrl: cover));
        }
      }
      return items;
    } catch (_) {
      return const [];
    }
  }

  static Future<List<Voice>> buscarVoiceActors(int characterId) async {
    final (_, voices) = await detalhesPersonagemComVozes(characterId);
    return voices;
  }

  static const _aniListAiringScheduleQuery = r'''
    query ($now: Int, $perPage: Int) {
      Page(page: 1, perPage: $perPage) {
        airingSchedules(airingAt_greater: $now, sort: TIME) {
          episode
          airingAt
          media {
            id
            idMal
            siteUrl
            title { romaji english native }
            coverImage { extraLarge large medium }
            bannerImage
            description(asHtml: false)
            episodes
            format
            status
            season
            seasonYear
            averageScore
            popularity
            genres
            isAdult
            rankings { rank allTime type }
          }
        }
      }
    }
  ''';

  /// Próximos episódios a ir ao ar (Calendário da Temporada via AniList).
  static Future<List<({int episode, DateTime airingAt, Anime anime})>>
  buscarProximosEpisodios({int limit = 12}) async {
    try {
      final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final data = await _aniListQuery(_aniListAiringScheduleQuery, {
        'now': nowSec,
        'perPage': limit * 2,
      });
      final schedules =
          ((data['Page'] as Map<String, dynamic>?)?['airingSchedules']
              as List? ??
          []);
      final seenMedia = <int>{};
      final items = <({int episode, DateTime airingAt, Anime anime})>[];
      for (final item in schedules.whereType<Map<String, dynamic>>()) {
        final media = item['media'] as Map<String, dynamic>?;
        if (media == null || media['isAdult'] == true) continue;
        final mediaId = media['id'] as int? ?? 0;
        if (mediaId == 0 || !seenMedia.add(mediaId)) continue;
        final ep = item['episode'] as int? ?? 1;
        final airingAtSec = item['airingAt'] as int? ?? nowSec;
        items.add((
          episode: ep,
          airingAt: DateTime.fromMillisecondsSinceEpoch(airingAtSec * 1000),
          anime: animeFromAniList(media),
        ));
        if (items.length >= limit) break;
      }
      return items;
    } catch (_) {
      return const [];
    }
  }

  static const _aniListMediaByIdQuery = r'''
    query ($id: Int, $type: MediaType) {
      Media(id: $id, type: $type) {
        id
        idMal
        siteUrl
        title { romaji english native }
        coverImage { extraLarge large medium }
        bannerImage
        description(asHtml: false)
        episodes
        chapters
        volumes
        format
        status
        season
        seasonYear
        averageScore
        popularity
        genres
        rankings { rank allTime type }
        staff(perPage: 2) {
          edges { role node { name { full } } }
        }
      }
    }
  ''';

  static Future<Anime?> buscarAnimePorId(int id) async {
    try {
      final data = await _aniListQuery(_aniListMediaByIdQuery, {
        'id': id,
        'type': 'ANIME',
      });
      final media = data['Media'] as Map<String, dynamic>?;
      return media != null ? animeFromAniList(media) : null;
    } catch (_) {
      return null;
    }
  }

  static Future<Manga?> buscarMangaPorId(int id) async {
    try {
      final data = await _aniListQuery(_aniListMediaByIdQuery, {
        'id': id,
        'type': 'MANGA',
      });
      final media = data['Media'] as Map<String, dynamic>?;
      return media != null ? mangaFromAniList(media) : null;
    } catch (_) {
      return null;
    }
  }

  static const _aniListCharacterMediaQuery = r'''
    query ($id: Int) {
      Character(id: $id) {
        id
        media(perPage: 16, sort: POPULARITY_DESC) {
          edges {
            characterRole
            node {
              id
              type
              title { romaji english }
              coverImage { extraLarge large medium }
              averageScore
              seasonYear
              isAdult
            }
          }
        }
      }
    }
  ''';

  /// Retorna os Animes e Mangás em que o personagem aparece (clicáveis para abrir detalhes).
  static Future<
    List<
      ({
        int id,
        bool isManga,
        String title,
        String coverUrl,
        double score,
        int? year,
        String role,
      })
    >
  >
  buscarObrasPersonagem(int characterId) async {
    try {
      final data = await _aniListQuery(_aniListCharacterMediaQuery, {
        'id': characterId,
      });
      final ch = data['Character'] as Map<String, dynamic>?;
      if (ch == null) return const [];
      final edges =
          ((ch['media'] as Map<String, dynamic>?)?['edges'] as List? ?? []);
      final seen = <String>{};
      final items =
          <
            ({
              int id,
              bool isManga,
              String title,
              String coverUrl,
              double score,
              int? year,
              String role,
            })
          >[];

      for (final edge in edges.whereType<Map<String, dynamic>>()) {
        final node = edge['node'] as Map<String, dynamic>? ?? {};
        if (node['isAdult'] == true) continue;
        final id = node['id'] as int? ?? 0;
        final type = (node['type'] as String? ?? 'ANIME').toUpperCase();
        final isManga = type == 'MANGA';
        if (id == 0 || !seen.add('${type}_$id')) continue;
        final titleObj = node['title'] as Map<String, dynamic>? ?? {};
        final title =
            (titleObj['romaji'] as String?) ??
            (titleObj['english'] as String?) ??
            '';
        final coverObj = node['coverImage'] as Map<String, dynamic>? ?? {};
        final cover =
            (coverObj['large'] as String?) ??
            (coverObj['extraLarge'] as String?) ??
            (coverObj['medium'] as String?) ??
            '';
        final avgScore = node['averageScore'] as num?;
        items.add((
          id: id,
          isManga: isManga,
          title: title,
          coverUrl: cover,
          score: avgScore != null ? avgScore.toDouble() / 10.0 : 0.0,
          year: node['seasonYear'] as int?,
          role: _mapRole(edge['characterRole']),
        ));
      }
      return items;
    } catch (_) {
      return const [];
    }
  }

  /// Busca Openings (OP) e Endings (ED) do anime via AnimeThemes API gratuita.
  /// No Flutter Web, o endpoint api.animethemes.moe não envia cabeçalho CORS;
  /// portanto só consulta diretamente em plataformas nativas (Android/iOS/Desktop).
  static Future<List<({String slug, String title, String artists})>>
  buscarTrilhasAnime(String animeTitle) async {
    final cleanName = animeTitle.trim();
    if (kIsWeb || cleanName.isEmpty) return const [];
    try {
      final uri = Uri.https('api.animethemes.moe', '/anime', {
        'filter[name]': cleanName,
        'include': 'animethemes.song.artists',
        'page[size]': '1',
      });
      final response = await http
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 6));
      if (response.statusCode != 200) return const [];

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final animeList = decoded['anime'] as List? ?? [];
      if (animeList.isEmpty) return const [];

      final first = animeList.first as Map<String, dynamic>;
      final themes = first['animethemes'] as List? ?? [];
      final results = <({String slug, String title, String artists})>[];
      for (final theme in themes.whereType<Map<String, dynamic>>()) {
        final slug = (theme['slug'] as String?) ?? '';
        final song = theme['song'] as Map<String, dynamic>?;
        final songTitle = (song?['title'] as String?) ?? '';
        if (songTitle.isEmpty) continue;
        final artistList = (song?['artists'] as List? ?? [])
            .whereType<Map<String, dynamic>>()
            .map((a) => (a['name'] as String?) ?? '')
            .where((n) => n.isNotEmpty)
            .join(', ');
        results.add((slug: slug, title: songTitle, artists: artistList));
      }
      return results;
    } catch (_) {
      return const [];
    }
  }

  static const _aniListMediaExtrasQuery = r'''
    query ($id: Int, $type: MediaType) {
      Media(id: $id, type: $type) {
        id
        trailer { id site }
        externalLinks { site url type }
        relations {
          edges {
            relationType
            node {
              id
              type
              title { romaji english }
              coverImage { large medium }
              averageScore
              seasonYear
              isAdult
            }
          }
        }
        recommendations(perPage: 10, sort: RATING_DESC) {
          nodes {
            mediaRecommendation {
              id
              type
              title { romaji english }
              coverImage { large medium }
              averageScore
              seasonYear
              isAdult
            }
          }
        }
      }
    }
  ''';

  static String _translateRelation(String raw) =>
      {
        'PREQUEL': 'Anterior',
        'SEQUEL': 'Sequência',
        'ADAPTATION': 'Adaptação',
        'SOURCE': 'Obra Original',
        'SIDE_STORY': 'Spin-off',
        'PARENT': 'Principal',
        'ALTERNATIVE': 'Alternativo',
        'SUMMARY': 'Resumo',
        'CHARACTER': 'Personagem',
        'OTHER': 'Relacionado',
      }[raw.toUpperCase()] ??
      'Relacionado';

  /// Busca Trailer oficial, Onde Assistir (streaming legal), Relações/Ordem da Franquia
  /// e Recomendações em uma única query GraphQL (com cache offline LRU automático).
  static Future<
    ({
      String? trailerUrl,
      List<({String site, String url})> streamingLinks,
      List<
        ({
          int id,
          bool isManga,
          String relationLabel,
          String title,
          String coverUrl,
          double score,
          int? year,
        })
      >
      relations,
      List<
        ({
          int id,
          bool isManga,
          String title,
          String coverUrl,
          double score,
          int? year,
        })
      >
      recommendations,
    })
  >
  buscarExtrasObra(int mediaId, {required bool isManga}) async {
    try {
      final data = await _aniListQuery(_aniListMediaExtrasQuery, {
        'id': mediaId,
        'type': isManga ? 'MANGA' : 'ANIME',
      });
      final media = data['Media'] as Map<String, dynamic>?;
      if (media == null) {
        return (
          trailerUrl: null,
          streamingLinks: const <({String site, String url})>[],
          relations:
              const <
                ({
                  int id,
                  bool isManga,
                  String relationLabel,
                  String title,
                  String coverUrl,
                  double score,
                  int? year,
                })
              >[],
          recommendations:
              const <
                ({
                  int id,
                  bool isManga,
                  String title,
                  String coverUrl,
                  double score,
                  int? year,
                })
              >[],
        );
      }

      String? trailerUrl;
      final trailer = media['trailer'] as Map<String, dynamic>?;
      final trailerId = trailer?['id'] as String?;
      final trailerSite = (trailer?['site'] as String?)?.toLowerCase();
      if (trailerId != null && trailerId.isNotEmpty) {
        if (trailerSite == 'youtube') {
          trailerUrl = 'https://www.youtube.com/watch?v=$trailerId';
        } else if (trailerSite == 'dailymotion') {
          trailerUrl = 'https://www.dailymotion.com/video/$trailerId';
        }
      }

      const allowedStreaming = {
        'crunchyroll',
        'netflix',
        'amazon prime video',
        'prime video',
        'disney+',
        'disney plus',
        'hulu',
        'max',
        'hbo max',
        'hidive',
        'youtube',
        'manga plus',
        'viz',
      };
      final links = <({String site, String url})>[];
      final seenSites = <String>{};
      for (final item in (media['externalLinks'] as List? ?? [])
          .whereType<Map<String, dynamic>>()) {
        final site = (item['site'] as String?) ?? '';
        final url = (item['url'] as String?) ?? '';
        final linkType = (item['type'] as String? ?? '').toUpperCase();
        if (site.isEmpty || url.isEmpty) continue;
        final isStreaming =
            linkType == 'STREAMING' ||
            allowedStreaming.contains(site.toLowerCase());
        if (isStreaming && seenSites.add(site.toLowerCase())) {
          links.add((site: site, url: url));
        }
      }

      final relations =
          <
            ({
              int id,
              bool isManga,
              String relationLabel,
              String title,
              String coverUrl,
              double score,
              int? year,
            })
          >[];
      final seenRel = <String>{};
      final relEdges =
          ((media['relations'] as Map<String, dynamic>?)?['edges'] as List? ??
              []);
      for (final edge in relEdges.whereType<Map<String, dynamic>>()) {
        final node = edge['node'] as Map<String, dynamic>?;
        if (node == null || node['isAdult'] == true) continue;
        final id = node['id'] as int? ?? 0;
        final type = (node['type'] as String? ?? 'ANIME').toUpperCase();
        if (id == 0 || !seenRel.add('${type}_$id')) continue;
        final titleObj = node['title'] as Map<String, dynamic>? ?? {};
        final title =
            (titleObj['romaji'] as String?) ??
            (titleObj['english'] as String?) ??
            '';
        final coverObj = node['coverImage'] as Map<String, dynamic>? ?? {};
        final cover =
            (coverObj['large'] as String?) ??
            (coverObj['medium'] as String?) ??
            '';
        final avg = node['averageScore'] as num?;
        relations.add((
          id: id,
          isManga: type == 'MANGA',
          relationLabel: _translateRelation(
            (edge['relationType'] as String?) ?? '',
          ),
          title: title,
          coverUrl: cover,
          score: avg != null ? avg.toDouble() / 10.0 : 0.0,
          year: node['seasonYear'] as int?,
        ));
      }

      final recommendations =
          <
            ({
              int id,
              bool isManga,
              String title,
              String coverUrl,
              double score,
              int? year,
            })
          >[];
      final seenRec = <String>{};
      final recNodes =
          ((media['recommendations'] as Map<String, dynamic>?)?['nodes']
              as List? ??
          []);
      for (final item in recNodes.whereType<Map<String, dynamic>>()) {
        final node = item['mediaRecommendation'] as Map<String, dynamic>?;
        if (node == null || node['isAdult'] == true) continue;
        final id = node['id'] as int? ?? 0;
        final type = (node['type'] as String? ?? 'ANIME').toUpperCase();
        if (id == 0 || !seenRec.add('${type}_$id')) continue;
        final titleObj = node['title'] as Map<String, dynamic>? ?? {};
        final title =
            (titleObj['romaji'] as String?) ??
            (titleObj['english'] as String?) ??
            '';
        final coverObj = node['coverImage'] as Map<String, dynamic>? ?? {};
        final cover =
            (coverObj['large'] as String?) ??
            (coverObj['medium'] as String?) ??
            '';
        final avg = node['averageScore'] as num?;
        recommendations.add((
          id: id,
          isManga: type == 'MANGA',
          title: title,
          coverUrl: cover,
          score: avg != null ? avg.toDouble() / 10.0 : 0.0,
          year: node['seasonYear'] as int?,
        ));
      }

      return (
        trailerUrl: trailerUrl,
        streamingLinks: links,
        relations: relations,
        recommendations: recommendations,
      );
    } catch (_) {
      return (
        trailerUrl: null,
        streamingLinks: const <({String site, String url})>[],
        relations:
            const <
              ({
                int id,
                bool isManga,
                String relationLabel,
                String title,
                String coverUrl,
                double score,
                int? year,
              })
            >[],
        recommendations:
            const <
              ({
                int id,
                bool isManga,
                String title,
                String coverUrl,
                double score,
                int? year,
              })
            >[],
      );
    }
  }

  /// Traduz texto em inglês (sinopse/biografia) para Português (PT-BR) sob demanda
  /// usando MyMemory API gratuita e salva o resultado no cache offline LRU.
  static Future<String?> traduzirParaPtBr(String text) async {
    final clean = text.trim();
    if (clean.isEmpty) return null;
    final cache = OfflineCacheService.instance;
    final cacheKey = 'tr_ptbr_${clean.hashCode}';
    final cached = await cache.loadJsonResponse(cacheKey);
    if (cached != null && cached['text'] is String) {
      return cached['text'] as String;
    }
    if (cache.isOffline) return null;

    try {
      // Divide em blocos de até 450 caracteres respeitando frases para não estourar limite
      final chunks = <String>[];
      var remaining = clean;
      while (remaining.length > 450) {
        var cut = remaining.lastIndexOf('. ', 450);
        if (cut < 120) cut = remaining.lastIndexOf(' ', 450);
        if (cut < 120) cut = 450;
        chunks.add(remaining.substring(0, cut + 1).trim());
        remaining = remaining.substring(cut + 1).trim();
        if (chunks.length >= 4) break;
      }
      if (remaining.isNotEmpty && chunks.length < 4) {
        chunks.add(remaining);
      }

      final translatedParts = <String>[];
      for (final chunk in chunks) {
        final uri = Uri.https('api.mymemory.translated.net', '/get', {
          'q': chunk,
          'langpair': 'en|pt-BR',
        });
        final resp = await http.get(uri).timeout(const Duration(seconds: 7));
        if (resp.statusCode != 200) return null;
        final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
        final translated =
            ((decoded['responseData']
                as Map<String, dynamic>?)?['translatedText'] as String?) ??
            '';
        if (translated.isEmpty) return null;
        translatedParts.add(translated);
      }

      final result = translatedParts.join(' ').trim();
      if (result.isNotEmpty) {
        await cache.saveJsonResponse(cacheKey, {'text': result});
        return result;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static const _aniListAdvancedSearchQuery = r'''
    query (
      $page: Int,
      $perPage: Int,
      $type: MediaType,
      $search: String,
      $genre: String,
      $season: MediaSeason,
      $seasonYear: Int,
      $status: MediaStatus,
      $format: MediaFormat,
      $sort: [MediaSort],
      $isAdult: Boolean
    ) {
      Page(page: $page, perPage: $perPage) {
        pageInfo { lastPage }
        media(
          type: $type,
          search: $search,
          genre: $genre,
          season: $season,
          seasonYear: $seasonYear,
          status: $status,
          format: $format,
          sort: $sort,
          isAdult: $isAdult
        ) {
          id
          siteUrl
          title { romaji english native }
          synonyms
          format
          source
          episodes
          chapters
          volumes
          status
          averageScore
          popularity
          favourites
          description(asHtml: false)
          season
          seasonYear
          genres
          isAdult
          coverImage { extraLarge large medium }
          staff(perPage: 3) { nodes { name { full } } }
        }
      }
    }
  ''';

  /// Busca avançada com filtros combináveis (Gênero, Temporada, Ano, Status, Formato e Ordenação).
  static Future<({List<Anime> animes, List<Manga> mangas})>
  buscarCatalogoFiltrado({
    required bool isAnime,
    String query = '',
    String? genre,
    String? season,
    int? year,
    String? status,
    String? format,
    String sort = 'SCORE_DESC',
    int limit = 24,
  }) async {
    final vars = <String, dynamic>{
      'page': 1,
      'perPage': limit,
      'type': isAnime ? 'ANIME' : 'MANGA',
      'sort': [sort],
      'isAdult': false,
    };
    if (query.trim().isNotEmpty) vars['search'] = query.trim();
    if (genre != null && genre.isNotEmpty) vars['genre'] = genre;
    if (isAnime && season != null && season.isNotEmpty) vars['season'] = season;
    if (year != null && year > 0) vars['seasonYear'] = year;
    if (status != null && status.isNotEmpty) vars['status'] = status;
    if (format != null && format.isNotEmpty) vars['format'] = format;

    final data = await _aniListQuery(_aniListAdvancedSearchQuery, vars);
    final mediaList =
        ((data['Page'] as Map<String, dynamic>?)?['media'] as List? ?? []);

    if (isAnime) {
      final animes =
          mediaList
              .asMap()
              .entries
              .map(
                (e) => animeFromAniList(
                  e.value as Map<String, dynamic>,
                  rank: e.key + 1,
                ),
              )
              .toList();
      return (animes: animes, mangas: const <Manga>[]);
    }
    final mangas =
        mediaList
            .asMap()
            .entries
            .map(
              (e) => mangaFromAniList(
                e.value as Map<String, dynamic>,
                rank: e.key + 1,
              ),
            )
            .toList();
    return (animes: const <Anime>[], mangas: mangas);
  }

  static const _aniListUserListQuery = r'''
    query ($userName: String, $type: MediaType) {
      MediaListCollection(userName: $userName, type: $type) {
        lists {
          entries {
            status
            score(format: POINT_10_DECIMAL)
            progress
            media {
              id
              title { romaji english }
              coverImage { large medium }
              averageScore
              episodes
              chapters
            }
          }
        }
      }
    }
  ''';

  /// Importa a lista pública (Animes e Mangás) de um usuário do AniList em 1 clique.
  static Future<
    List<
      ({
        int id,
        String mediaType,
        String title,
        String imageUrl,
        double globalScore,
        int? totalCount,
        String status,
        double? userScore,
        int progress,
      })
    >
  >
  importarListaAniList(String userName) async {
    final cleanUser = userName.trim().replaceFirst(RegExp(r'^@'), '');
    if (cleanUser.isEmpty) return const [];

    final imported =
        <
          ({
            int id,
            String mediaType,
            String title,
            String imageUrl,
            double globalScore,
            int? totalCount,
            String status,
            double? userScore,
            int progress,
          })
        >[];

    for (final type in const ['ANIME', 'MANGA']) {
      try {
        final data = await _aniListQuery(_aniListUserListQuery, {
          'userName': cleanUser,
          'type': type,
        });
        final collection = data['MediaListCollection'] as Map<String, dynamic>?;
        final lists = collection?['lists'] as List? ?? [];
        for (final group in lists.whereType<Map<String, dynamic>>()) {
          final entries = group['entries'] as List? ?? [];
          for (final entry in entries.whereType<Map<String, dynamic>>()) {
            final media = entry['media'] as Map<String, dynamic>?;
            if (media == null) continue;
            final id = media['id'] as int? ?? 0;
            if (id == 0) continue;
            final titleObj = media['title'] as Map<String, dynamic>? ?? {};
            final title =
                (titleObj['romaji'] as String?) ??
                (titleObj['english'] as String?) ??
                '';
            final coverObj = media['coverImage'] as Map<String, dynamic>? ?? {};
            final cover =
                (coverObj['large'] as String?) ??
                (coverObj['medium'] as String?) ??
                '';
            final avg = media['averageScore'] as num?;
            final rawScore = (entry['score'] as num?)?.toDouble();
            imported.add((
              id: id,
              mediaType: type == 'MANGA' ? 'manga' : 'anime',
              title: title,
              imageUrl: cover,
              globalScore: avg != null ? avg.toDouble() / 10.0 : 0.0,
              totalCount:
                  type == 'MANGA'
                      ? (media['chapters'] as int?)
                      : (media['episodes'] as int?),
              status: (entry['status'] as String?) ?? 'PLANNING',
              userScore:
                  (rawScore != null && rawScore > 0) ? rawScore : null,
              progress: (entry['progress'] as int?) ?? 0,
            ));
          }
        }
      } catch (_) {
        // Se uma das listas (ex.: MANGA) estiver vazia/indisponível, segue para a outra
      }
    }
    return imported;
  }
}
