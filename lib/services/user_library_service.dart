import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../colors/app_colors.dart';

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

class UserLibraryService extends ChangeNotifier {
  UserLibraryService._();
  static final UserLibraryService instance = UserLibraryService._();

  static const _libraryKey = 'anipulse_library_v1';
  static const _profileKey = 'anipulse_profile_v1';

  final Map<String, LibraryEntry> _entries = {};
  UserProfile _profile = const UserProfile();
  bool _loaded = false;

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
    if (_loaded) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawLib = prefs.getString(_libraryKey);
      if (rawLib != null && rawLib.isNotEmpty) {
        final decoded = json.decode(rawLib) as List<dynamic>;
        _entries.clear();
        for (final item in decoded) {
          if (item is Map<String, dynamic>) {
            final entry = LibraryEntry.fromJson(item);
            _entries[entry.key] = entry;
          }
        }
      }
      final rawProfile = prefs.getString(_profileKey);
      if (rawProfile != null && rawProfile.isNotEmpty) {
        final decoded = json.decode(rawProfile) as Map<String, dynamic>;
        _profile = UserProfile.fromJson(decoded);
      }
    } catch (e) {
      debugPrint('Erro ao carregar biblioteca local: $e');
    } finally {
      _loaded = true;
      notifyListeners();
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
    } else {
      _entries[entry.key] = entry;
    }
    notifyListeners();
    await _persistLibrary();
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
  }

  Future<void> updateProfile(UserProfile updated) async {
    _profile = updated;
    notifyListeners();
    await _persistProfile();
  }
}
