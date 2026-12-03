import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;
import '../api_service.dart';
import '../colors/app_colors.dart';
import '../config/supabase_config.dart';
import 'auth_service.dart';
import 'offline_cache_service.dart';

enum WatchStatus {
  watching,
  planToWatch,
  completed,
  paused,
  dropped,
}

extension WatchStatusMeta on WatchStatus {
  String label({bool isManga = false}) {
    switch (this) {
      case WatchStatus.watching:
        return isManga ? 'Lendo' : 'Assistindo';
      case WatchStatus.planToWatch:
        return isManga ? 'Quero ler' : 'Quero assistir';
      case WatchStatus.completed:
        return 'Concluído';
      case WatchStatus.paused:
        return 'Pausado';
      case WatchStatus.dropped:
        return 'Dropado';
    }
  }

  IconData get icon {
    switch (this) {
      case WatchStatus.watching:
        return Icons.play_circle_filled_rounded;
      case WatchStatus.planToWatch:
        return Icons.bookmark_added_rounded;
      case WatchStatus.completed:
        return Icons.check_circle_rounded;
      case WatchStatus.paused:
        return Icons.pause_circle_filled_rounded;
      case WatchStatus.dropped:
        return Icons.cancel_rounded;
    }
  }

  Color get color {
    switch (this) {
      case WatchStatus.watching:
        return AppColors.success;
      case WatchStatus.planToWatch:
        return const Color(0xFF38BDF8);
      case WatchStatus.completed:
        return AppColors.gold;
      case WatchStatus.paused:
        return const Color(0xFFA78BFA);
      case WatchStatus.dropped:
        return AppColors.accent;
    }
  }
}

class LibraryEntry {
  final int id;
  final String mediaType; // 'anime' | 'manga'
  final String title;
  final String imageUrl;
  final double globalScore;
  final int? totalCount;
  final WatchStatus? status;
  final bool isFavorite;
  final double? userScore; // 0.5 .. 10.0
  final int progress;
  final DateTime updatedAt;

  const LibraryEntry({
    required this.id,
    required this.mediaType,
    required this.title,
    required this.imageUrl,
    required this.globalScore,
    this.totalCount,
    this.status,
    this.isFavorite = false,
    this.userScore,
    this.progress = 0,
    required this.updatedAt,
  });

  String get key => '${mediaType}_$id';
  bool get isManga => mediaType == 'manga';
  bool get isEmpty => status == null && !isFavorite && userScore == null;

  LibraryEntry copyWith({
    WatchStatus? status,
    bool clearStatus = false,
    bool? isFavorite,
    double? userScore,
    bool clearUserScore = false,
    int? progress,
    DateTime? updatedAt,
  }) {
    return LibraryEntry(
      id: id,
      mediaType: mediaType,
      title: title,
      imageUrl: imageUrl,
      globalScore: globalScore,
      totalCount: totalCount,
      status: clearStatus ? null : (status ?? this.status),
      isFavorite: isFavorite ?? this.isFavorite,
      userScore: clearUserScore ? null : (userScore ?? this.userScore),
      progress: progress ?? this.progress,
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'mediaType': mediaType,
    'title': title,
    'imageUrl': imageUrl,
    'globalScore': globalScore,
    'totalCount': totalCount,
    'status': status?.name,
    'isFavorite': isFavorite,
    'userScore': userScore,
    'progress': progress,
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory LibraryEntry.fromJson(Map<String, dynamic> json) {
    final statusName = json['status'] as String?;
    WatchStatus? parsedStatus;
    if (statusName != null) {
      for (final s in WatchStatus.values) {
        if (s.name == statusName) {
          parsedStatus = s;
          break;
        }
      }
    }
    return LibraryEntry(
      id: (json['id'] as num).toInt(),
      mediaType: (json['mediaType'] as String?) ?? 'anime',
      title: (json['title'] as String?) ?? '',
      imageUrl: (json['imageUrl'] as String?) ?? '',
      globalScore: (json['globalScore'] as num?)?.toDouble() ?? 0.0,
      totalCount: (json['totalCount'] as num?)?.toInt(),
      status: parsedStatus,
      isFavorite: (json['isFavorite'] as bool?) ?? false,
      userScore: (json['userScore'] as num?)?.toDouble(),
      progress: (json['progress'] as num?)?.toInt() ?? 0,
      updatedAt:
          DateTime.tryParse((json['updatedAt'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}

class UserProfile {
  final String displayName;
  final String handle;
  final String bio;
  final int avatarColorIndex;

  const UserProfile({
    this.displayName = 'Otaku Explorer',
    this.handle = '@anipulse_user',
    this.bio = 'Acompanhando meus animes, mangás e dublagens favoritas.',
    this.avatarColorIndex = 0,
  });

  UserProfile copyWith({
    String? displayName,
    String? handle,
    String? bio,
    int? avatarColorIndex,
  }) {
    return UserProfile(
      displayName: displayName ?? this.displayName,
      handle: handle ?? this.handle,
      bio: bio ?? this.bio,
      avatarColorIndex: avatarColorIndex ?? this.avatarColorIndex,
    );
  }

  Map<String, dynamic> toJson() => {
    'displayName': displayName,
    'handle': handle,
    'bio': bio,
    'avatarColorIndex': avatarColorIndex,
  };

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
    displayName: (json['displayName'] as String?) ?? 'Otaku Explorer',
    handle: (json['handle'] as String?) ?? '@anipulse_user',
    bio:
        (json['bio'] as String?) ??
        'Acompanhando meus animes, mangás e dublagens favoritas.',
    avatarColorIndex: (json['avatarColorIndex'] as num?)?.toInt() ?? 0,
  );
}

class ProfileComparisonResult {
  final String friendName;
  final int commonCount;
  final int affinityPercent;
  final List<String> commonTitles;

  const ProfileComparisonResult({
    required this.friendName,
    required this.commonCount,
    required this.affinityPercent,
    required this.commonTitles,
  });
}

class UserLibraryService extends ChangeNotifier {
  UserLibraryService._();
  static final UserLibraryService instance = UserLibraryService._();

  static const _legacyLibraryKey = 'anipulse_library_v1';
  static const _legacyProfileKey = 'anipulse_profile_v1';

  final Map<String, LibraryEntry> _entries = {};
  UserProfile _profile = const UserProfile();
  bool _loaded = false;
  bool _authListenerBound = false;
  bool _isSyncingCloud = false;
  String _loadedScope = 'guest';

  bool get isSyncingCloud => _isSyncingCloud;
  bool get _canSyncCloud =>
      SupabaseConfig.isReady &&
      AuthService.instance.isAuthenticated &&
      !OfflineCacheService.instance.isOffline;

  void _bindAuthListener() {
    if (_authListenerBound) return;
    _authListenerBound = true;
    AuthService.instance.addListener(() {
      final nextScope = AuthService.instance.activeScopeId;
      if (nextScope != _loadedScope) {
        unawaited(
          reloadForCurrentUser(migrateGuestIfEmpty: nextScope != 'guest'),
        );
      }
    });
    OfflineCacheService.instance.addReconnectListener(() {
      if (_canSyncCloud) {
        unawaited(syncWithCloud());
      }
    });
  }

  String get _libraryKey =>
      _loadedScope == 'guest'
          ? _legacyLibraryKey
          : 'anipulse_library_${_loadedScope}_v1';

  String get _profileKey =>
      _loadedScope == 'guest'
          ? _legacyProfileKey
          : 'anipulse_profile_${_loadedScope}_v1';

  UserProfile get profile => _profile;
  bool get isLoaded => _loaded;

  List<LibraryEntry> get allEntries {
    final list = _entries.values.toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  List<LibraryEntry> get favorites =>
      allEntries.where((e) => e.isFavorite).toList();

  List<LibraryEntry> byStatus(WatchStatus status) =>
      allEntries.where((e) => e.status == status).toList();

  int get totalCount => _entries.length;
  int get watchingCount => byStatus(WatchStatus.watching).length;
  int get planCount => byStatus(WatchStatus.planToWatch).length;
  int get completedCount => byStatus(WatchStatus.completed).length;
  int get favoritesCount => favorites.length;

  double? get averageUserScore {
    final rated =
        _entries.values
            .where((e) => e.userScore != null && e.userScore! > 0)
            .toList();
    if (rated.isEmpty) return null;
    final sum = rated.fold<double>(0, (acc, e) => acc + e.userScore!);
    return sum / rated.length;
  }

  LibraryEntry? getEntry(String mediaType, int id) =>
      _entries['${mediaType}_$id'];

  Future<void> ensureLoaded() async {
    _bindAuthListener();
    await AuthService.instance.ensureLoaded();
    final desiredScope = AuthService.instance.activeScopeId;
    if (_loaded && _loadedScope == desiredScope) return;
    await reloadForCurrentUser();
  }

  Future<void> reloadForCurrentUser({bool migrateGuestIfEmpty = false}) async {
    _bindAuthListener();
    await AuthService.instance.ensureLoaded();
    final previousEntries = Map<String, LibraryEntry>.from(_entries);
    _loadedScope = AuthService.instance.activeScopeId;
    _entries.clear();
    _profile = const UserProfile();

    try {
      final prefs = await SharedPreferences.getInstance();
      final rawLib = prefs.getString(_libraryKey);
      if (rawLib != null && rawLib.isNotEmpty) {
        final decoded = json.decode(rawLib) as List<dynamic>;
        for (final item in decoded) {
          if (item is Map<String, dynamic>) {
            final entry = LibraryEntry.fromJson(item);
            _entries[entry.key] = entry;
          }
        }
      } else if (migrateGuestIfEmpty &&
          _loadedScope != 'guest' &&
          previousEntries.isNotEmpty) {
        _entries.addAll(previousEntries);
        await _persistLibrary();
      }

      final rawProfile = prefs.getString(_profileKey);
      if (rawProfile != null && rawProfile.isNotEmpty) {
        final decoded = json.decode(rawProfile) as Map<String, dynamic>;
        _profile = UserProfile.fromJson(decoded);
      } else if (AuthService.instance.currentUser != null) {
        final u = AuthService.instance.currentUser!;
        _profile = UserProfile(
          displayName: u.name,
          handle: u.handle,
          bio: 'Acompanhando meus animes, mangás e dublagens favoritas.',
        );
        await _persistProfile();
      }
    } catch (e) {
      debugPrint('Erro ao carregar biblioteca local: $e');
    } finally {
      _loaded = true;
      notifyListeners();
    }

    if (_canSyncCloud) {
      unawaited(syncWithCloud());
    }
  }

  /// Sincroniza perfil e lista com o Supabase (Postgres + RLS).
  /// Estratégia offline-first: mantém cache local e faz merge pelo `updatedAt` mais recente.
  Future<void> syncWithCloud() async {
    if (!_canSyncCloud || _isSyncingCloud) return;
    final user = AuthService.instance.currentUser;
    if (user == null) return;

    _isSyncingCloud = true;
    notifyListeners();
    try {
      final client = sb.Supabase.instance.client;

      // 1. Perfil
      final profileRow =
          await client
              .from('profiles')
              .select('display_name, handle, bio, avatar_color')
              .eq('id', user.id)
              .maybeSingle();
      if (profileRow != null) {
        _profile = UserProfile(
          displayName:
              (profileRow['display_name'] as String?) ?? _profile.displayName,
          handle: (profileRow['handle'] as String?) ?? _profile.handle,
          bio: (profileRow['bio'] as String?) ?? _profile.bio,
          avatarColorIndex:
              (profileRow['avatar_color'] as num?)?.toInt() ??
              _profile.avatarColorIndex,
        );
        await _persistProfile();
      } else {
        await _pushProfileToCloud(_profile);
      }

      // 2. Biblioteca (merge local <-> nuvem)
      final rows = await client
          .from('library_entries')
          .select()
          .eq('user_id', user.id);

      final cloudMap = <String, LibraryEntry>{};
      for (final raw in (rows as List<dynamic>)) {
        if (raw is! Map<String, dynamic>) continue;
        final statusName = raw['status'] as String?;
        WatchStatus? parsedStatus;
        if (statusName != null) {
          for (final s in WatchStatus.values) {
            if (s.name == statusName) {
              parsedStatus = s;
              break;
            }
          }
        }
        final entry = LibraryEntry(
          id: (raw['media_id'] as num).toInt(),
          mediaType: (raw['media_type'] as String?) ?? 'anime',
          title: (raw['title'] as String?) ?? '',
          imageUrl: (raw['image_url'] as String?) ?? '',
          globalScore: (raw['global_score'] as num?)?.toDouble() ?? 0.0,
          totalCount: (raw['total_count'] as num?)?.toInt(),
          status: parsedStatus,
          isFavorite: (raw['is_favorite'] as bool?) ?? false,
          userScore: (raw['user_score'] as num?)?.toDouble(),
          progress: (raw['progress'] as num?)?.toInt() ?? 0,
          updatedAt:
              DateTime.tryParse((raw['updated_at'] as String?) ?? '') ??
              DateTime.now(),
        );
        cloudMap[entry.key] = entry;
      }

      final toPush = <LibraryEntry>[];
      for (final local in _entries.values) {
        final remote = cloudMap[local.key];
        if (remote == null || local.updatedAt.isAfter(remote.updatedAt)) {
          toPush.add(local);
        }
      }
      for (final remote in cloudMap.values) {
        final local = _entries[remote.key];
        if (local == null || remote.updatedAt.isAfter(local.updatedAt)) {
          _entries[remote.key] = remote;
        }
      }

      if (toPush.isNotEmpty) {
        await client
            .from('library_entries')
            .upsert(
              toPush.map((e) => _entryToCloudRow(user.id, e)).toList(),
              onConflict: 'user_id,media_type,media_id',
            );
      }

      await _persistLibrary();
    } catch (e) {
      debugPrint('Sync Supabase falhou (mantendo cache offline): $e');
    } finally {
      _isSyncingCloud = false;
      notifyListeners();
    }
  }

  Map<String, dynamic> _entryToCloudRow(String userId, LibraryEntry e) => {
    'user_id': userId,
    'media_type': e.mediaType,
    'media_id': e.id,
    'title': e.title,
    'image_url': e.imageUrl,
    'global_score': e.globalScore,
    'total_count': e.totalCount,
    'status': e.status?.name,
    'is_favorite': e.isFavorite,
    'user_score': e.userScore,
    'progress': e.progress,
    'updated_at': e.updatedAt.toUtc().toIso8601String(),
  };

  Future<void> _pushEntryToCloud(LibraryEntry entry) async {
    if (!_canSyncCloud) return;
    final user = AuthService.instance.currentUser;
    if (user == null) return;
    try {
      await sb.Supabase.instance.client
          .from('library_entries')
          .upsert(
            _entryToCloudRow(user.id, entry),
            onConflict: 'user_id,media_type,media_id',
          );
    } catch (e) {
      debugPrint('Push entry Supabase falhou (salvo offline): $e');
    }
  }

  Future<void> _deleteEntryFromCloud(String mediaType, int id) async {
    if (!_canSyncCloud) return;
    final user = AuthService.instance.currentUser;
    if (user == null) return;
    try {
      await sb.Supabase.instance.client
          .from('library_entries')
          .delete()
          .eq('user_id', user.id)
          .eq('media_type', mediaType)
          .eq('media_id', id);
    } catch (e) {
      debugPrint('Delete entry Supabase falhou: $e');
    }
  }

  Future<void> _pushProfileToCloud(UserProfile profile) async {
    if (!_canSyncCloud) return;
    final user = AuthService.instance.currentUser;
    if (user == null) return;
    try {
      await sb.Supabase.instance.client.from('profiles').upsert({
        'id': user.id,
        'display_name': profile.displayName,
        'handle': profile.handle,
        'bio': profile.bio,
        'avatar_color': profile.avatarColorIndex,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
    } catch (e) {
      debugPrint('Push profile Supabase falhou (salvo offline): $e');
    }
  }

  /// Gera um código compacto Base64 para compartilhar e comparar afinidade com amigos.
  String exportComparisonCode() {
    final payload = {
      'n': _profile.displayName,
      'e':
          _entries.values
              .map(
                (e) => {
                  'k': e.key,
                  't': e.title,
                  's': e.userScore ?? e.globalScore,
                },
              )
              .toList(),
    };
    return base64UrlEncode(utf8.encode(jsonEncode(payload)));
  }

  /// Compara sua lista com o código compartilhado por um amigo (funciona offline).
  ProfileComparisonResult? compareWithCode(String rawCode) {
    try {
      final clean = rawCode.trim();
      if (clean.isEmpty) return null;
      final decoded =
          jsonDecode(utf8.decode(base64Url.decode(clean)))
              as Map<String, dynamic>;
      final friendName = (decoded['n'] as String?) ?? 'Amigo';
      final friendItems =
          (decoded['e'] as List<dynamic>? ?? [])
              .whereType<Map<String, dynamic>>()
              .toList();
      final friendMap = <String, ({String title, double score})>{};
      for (final item in friendItems) {
        final k = (item['k'] as String?) ?? '';
        if (k.isEmpty) continue;
        friendMap[k] = (
          title: (item['t'] as String?) ?? '',
          score: (item['s'] as num?)?.toDouble() ?? 7.0,
        );
      }

      final commonTitles = <String>[];
      var scoreSimilaritySum = 0.0;
      for (final entry in _entries.values) {
        final match = friendMap[entry.key];
        if (match != null) {
          commonTitles.add(entry.title);
          final myScore = entry.userScore ?? entry.globalScore;
          final diff = (myScore - match.score).abs();
          scoreSimilaritySum += (10.0 - diff).clamp(0.0, 10.0) / 10.0;
        }
      }

      final unionSize = {..._entries.keys, ...friendMap.keys}.length;
      final overlapRatio =
          unionSize == 0 ? 0.0 : commonTitles.length / unionSize;
      final ratingRatio =
          commonTitles.isEmpty
              ? 0.0
              : scoreSimilaritySum / commonTitles.length;
      final affinity =
          commonTitles.isEmpty
              ? 0
              : ((overlapRatio * 40 + ratingRatio * 60).round()).clamp(1, 100);

      return ProfileComparisonResult(
        friendName: friendName,
        commonCount: commonTitles.length,
        affinityPercent: affinity,
        commonTitles: commonTitles,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _persistLibrary() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = json.encode(
        _entries.values.map((e) => e.toJson()).toList(),
      );
      await prefs.setString(_libraryKey, encoded);
    } catch (e) {
      debugPrint('Erro ao salvar biblioteca local: $e');
    }
  }

  Future<void> _persistProfile() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_profileKey, json.encode(_profile.toJson()));
    } catch (e) {
      debugPrint('Erro ao salvar perfil local: $e');
    }
  }

  Future<void> upsertEntry(LibraryEntry entry) async {
    if (entry.isEmpty) {
      _entries.remove(entry.key);
      notifyListeners();
      await _persistLibrary();
      unawaited(_deleteEntryFromCloud(entry.mediaType, entry.id));
    } else {
      _entries[entry.key] = entry;
      notifyListeners();
      await _persistLibrary();
      unawaited(_pushEntryToCloud(entry));
    }
  }

  Future<void> toggleFavorite({
    required int id,
    required String mediaType,
    required String title,
    required String imageUrl,
    required double globalScore,
    int? totalCount,
  }) async {
    final existing = getEntry(mediaType, id);
    final updated =
        existing != null
            ? existing.copyWith(isFavorite: !existing.isFavorite)
            : LibraryEntry(
              id: id,
              mediaType: mediaType,
              title: title,
              imageUrl: imageUrl,
              globalScore: globalScore,
              totalCount: totalCount,
              isFavorite: true,
              updatedAt: DateTime.now(),
            );
    await upsertEntry(updated);
  }

  Future<void> incrementProgress(String mediaType, int id) async {
    final existing = getEntry(mediaType, id);
    if (existing == null) return;
    final next = existing.progress + 1;
    final maxCount = existing.totalCount;
    final clamped =
        (maxCount != null && maxCount > 0 && next > maxCount) ? maxCount : next;
    final completed =
        maxCount != null && maxCount > 0 && clamped >= maxCount;
    await upsertEntry(
      existing.copyWith(
        progress: clamped,
        status: completed ? WatchStatus.completed : existing.status,
      ),
    );
  }

  Future<void> removeEntry(String mediaType, int id) async {
    _entries.remove('${mediaType}_$id');
    notifyListeners();
    await _persistLibrary();
    unawaited(_deleteEntryFromCloud(mediaType, id));
  }

  Future<void> updateProfile(UserProfile updated) async {
    _profile = updated;
    notifyListeners();
    await _persistProfile();
    unawaited(_pushProfileToCloud(updated));
  }

  /// Importa em 1 clique a lista pública de um usuário do AniList e sincroniza com a nuvem.
  Future<int> importFromAniList(String username) async {
    final items = await ApiService.importarListaAniList(username);
    if (items.isEmpty) return 0;

    WatchStatus mapStatus(String raw) {
      switch (raw.toUpperCase()) {
        case 'CURRENT':
        case 'REPEATING':
          return WatchStatus.watching;
        case 'COMPLETED':
          return WatchStatus.completed;
        case 'PAUSED':
          return WatchStatus.paused;
        case 'DROPPED':
          return WatchStatus.dropped;
        default:
          return WatchStatus.planToWatch;
      }
    }

    var count = 0;
    final now = DateTime.now();
    for (final item in items) {
      final entry = LibraryEntry(
        id: item.id,
        mediaType: item.mediaType,
        title: item.title,
        imageUrl: item.imageUrl,
        globalScore: item.globalScore,
        totalCount: item.totalCount,
        status: mapStatus(item.status),
        isFavorite: _entries['${item.mediaType}_${item.id}']?.isFavorite ?? false,
        userScore: item.userScore,
        progress: item.progress,
        updatedAt: now,
      );
      _entries[entry.key] = entry;
      count++;
    }

    notifyListeners();
    await _persistLibrary();
    if (_canSyncCloud) {
      unawaited(syncWithCloud());
    }
    return count;
  }
}
